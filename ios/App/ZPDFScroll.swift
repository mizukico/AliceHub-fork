import PDFKit
import UIKit

/// A PDF read as one continuous vertical column: every page is a cell in a single scroll view, pages are rendered only
/// while visible (plus one screen either side) and released again, the pinch zoom is anchored at the fingers, and the
/// reading position is a ratio of the content height so it restores exactly (#W1142 3).
final class ZPDFScrollView: UIScrollView, UIScrollViewDelegate {
    /// Called while scrolling with the reading position as a 0…1 ratio.
    var onScroll: ((CGFloat) -> Void)?

    private let document: PDFDocument
    private let container = UIView()
    private var pageViews: [UIImageView] = []
    private var pageRects: [CGRect] = []
    private var renderedScale: CGFloat = 0
    /// Page bitmaps, keyed by page and render scale: a re-scroll hits the cache instead of rasterising again.
    private var pageCache = NSCache<NSString, UIImage>()
    /// Pages being rendered on the background queue, so one scroll pass does not queue the same page twice.
    private var rendering: Set<String> = []
    private var pageCount: Int { document.pageCount }
    /// Page aspect ratios, read once: `PDFDocument.page(at:)` on every zoom tick was the cost that froze a 104-page zoom.
    private let pageAspects: [CGFloat]

    init(document: PDFDocument) {
        self.document = document
        var aspects: [CGFloat] = []
        aspects.reserveCapacity(document.pageCount)
        for index in 0..<document.pageCount {
            let box = document.page(at: index)?.bounds(for: .mediaBox) ?? .zero
            aspects.append(box.width > 0 && box.height > 0 ? box.height / box.width : 1)
        }
        pageAspects = aspects
        super.init(frame: .zero)
        self.delegate = self
        backgroundColor = .clear
        showsVerticalScrollIndicator = true
        contentInsetAdjustmentBehavior = .never
        minimumZoomScale = 1
        maximumZoomScale = 4
        bouncesZoom = true
        decelerationRate = .normal
        container.backgroundColor = .clear
        addSubview(container)

        pageViews = (0..<pageCount).map { _ in
            let view = UIImageView()
            view.contentMode = .scaleAspectFit
            view.backgroundColor = .clear
            container.addSubview(view)
            return view
        }
    }

    required init?(coder: NSCoder) { nil }

    private var laidOutWidth: CGFloat = 0
    private var zoomLaidOut: CGFloat = 1
    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1 else { return }
        // Only a real width change re-lays the column: this runs on every pass otherwise, and a 104-page column does not
        // need re-measuring for an unchanged width (2026-12-08).
        if abs(bounds.width - laidOutWidth) > 0.5 {
            laidOutWidth = bounds.width
            layoutPages()
        }
        renderVisiblePages()
    }

    /// Lays the pages out as one column at the current width. Called on every size change and on a zoom step.
    private func layoutPages() {
        let width = bounds.width / zoomScale
        guard width > 1 else { return }
        var y: CGFloat = 0
        var rects: [CGRect] = []
        rects.reserveCapacity(pageCount)
        for aspect in pageAspects {
            let height = width * aspect
            rects.append(CGRect(x: 0, y: y, width: width, height: height))
            y += height
        }
        pageRects = rects
        container.frame = CGRect(x: 0, y: 0, width: width, height: max(y, 1))
        contentSize = container.frame.size
        for (index, view) in pageViews.enumerated() where index < rects.count {
            view.frame = rects[index]
        }
    }

    /// Renders the visible pages and one screen either side; everything else is dropped, so a 500-page PDF costs three
    /// page bitmaps at a time.
    private func renderVisiblePages() {
        guard !pageRects.isEmpty else { return }
        ZMainThreadWatchdog.shared.begin("pdf scroll frame")
        defer { ZMainThreadWatchdog.shared.end() }
        let scale = zoomScale * UIScreen.main.scale
        if abs(scale - renderedScale) > 0.01 {
            renderedScale = scale
            for view in pageViews { view.image = nil }
        }
        let visible = CGRect(origin: contentOffset, size: bounds.size)
        let window = visible.insetBy(dx: 0, dy: -visible.height)
        for (index, view) in pageViews.enumerated() {
            guard index < pageRects.count else { continue }
            let rect = pageRects[index]
            if rect.intersects(window) {
                if view.image == nil { requestPage(index) }
            } else if view.image != nil {
                view.image = nil
            }
        }
    }

    /// A visible page: cached bitmap immediately, otherwise a flat placeholder now and the bitmap when the background
    /// render finishes. Rasterising here was the "scroll into a new page freezes for seconds" report (2026-12-07).
    private func requestPage(_ index: Int) {
        guard index < pageRects.count else { return }
        let scale = renderedScale > 0 ? renderedScale : UIScreen.main.scale
        let key = "\(index)@\(Int(scale * 100))"
        if let cached = pageCache.object(forKey: key as NSString) {
            pageViews[index].image = cached
            return
        }
        if rendering.contains(key) { return }
        rendering.insert(key)
        pageViews[index].backgroundColor = UIColor(white: 0.96, alpha: 1)
        let target = pageRects[index].size
        let page = document.page(at: index)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let image = page.flatMap { page in
                ZTimed("pdf page raster index=\(index) size=\(Int(target.width))x\(Int(target.height))") {
                    ZPDFScrollView.rasterise(page, size: target, scale: scale)
                }
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.rendering.remove(key)
                if let image {
                    self.pageCache.setObject(image, forKey: key as NSString)
                    if index < self.pageViews.count, self.pageViews[index].image == nil,
                       abs(self.renderedScale - scale) < 0.01 || self.renderedScale == 0 {
                        self.pageViews[index].image = image
                        self.pageViews[index].backgroundColor = .clear
                    }
                }
            }
        }
    }

    /// Draws one page into a bitmap; runs on a background queue.
    private static func rasterise(_ page: PDFPage, size: CGSize, scale: CGFloat) -> UIImage? {
        let box = page.bounds(for: .mediaBox)
        guard box.width > 0, box.height > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let cg = context.cgContext
            cg.saveGState()
            cg.translateBy(x: 0, y: size.height)
            cg.scaleBy(x: size.width / box.width, y: -size.height / box.height)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()
        }
    }

    private func renderPage(_ index: Int) -> UIImage? {
        guard let page = document.page(at: index) else { return nil }
        let box = page.bounds(for: .mediaBox)
        guard box.width > 0, box.height > 0 else { return nil }
        let target = pageRects[index].size
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = renderedScale > 0 ? renderedScale : UIScreen.main.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: target))
            let cg = context.cgContext
            cg.saveGState()
            cg.translateBy(x: 0, y: target.height)
            cg.scaleBy(x: target.width / box.width, y: -target.height / box.height)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()
        }
    }

    // MARK: - Zoom

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { container }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        // Re-layout only when the zoom really moved: a pinch streams many tiny deltas.
        if abs(zoomScale - zoomLaidOut) > 0.01 {
            zoomLaidOut = zoomScale
            renderedScale = 0      // force a re-render at the new scale on the next pass
            layoutPages()
        }
        renderVisiblePages()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let scrollable = max(1, contentSize.height - bounds.height)
        onScroll?(min(1, max(0, contentOffset.y / scrollable)))
        renderVisiblePages()
    }

    // MARK: - Position

    /// Restores a 0…1 reading position once the layout is final.
    func restore(ratio: CGFloat) {
        layoutIfNeeded()
        let scrollable = max(0, contentSize.height - bounds.height)
        setContentOffset(CGPoint(x: 0, y: scrollable * min(1, max(0, ratio))), animated: false)
        renderVisiblePages()
    }

    var currentRatio: CGFloat {
        let scrollable = max(1, contentSize.height - bounds.height)
        return min(1, max(0, contentOffset.y / scrollable))
    }
}
