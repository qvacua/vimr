/// Tae Won Ha - http://taewon.de - @hataewon
/// See LICENSE

import Nimble
import OrderedCollections
import XCTest

class IgnoreServiceTest: XCTestCase {
  var base: URL!
  var service: IgnoreService!

  override func setUp() {
    self.base = Bundle(for: type(of: self)).url(
      forResource: "ignore-service-test",
      withExtension: nil,
      subdirectory: "Resources"
    )!
    self.service = IgnoreService(count: 100, root: self.base)

    super.setUp()
  }

  func testDeepest() {
    let ignoreAaa = self.service.ignore(for: self.base.appendingPathComponent("a/aa/aaa"))!

    expect(ignoreAaa.filters.count).to(beGreaterThanOrEqualTo(4))
    expect(ignoreAaa.filters[back: 0].pattern).to(equal("last-level"))
    expect(ignoreAaa.filters[back: 1].pattern).to(equal("level-aaa"))
    expect(ignoreAaa.filters[back: 2].pattern).to(equal("level-a"))
    expect(ignoreAaa.filters[back: 3].pattern).to(equal("root-level"))
  }

  func testWholeTree() {
    let ignoreBase = self.service.ignore(for: self.base)!
    let ignoreA = self.service.ignore(for: self.base.appendingPathComponent("a/"))!
    let ignoreAa = self.service.ignore(for: self.base.appendingPathComponent("a/aa/"))!
    let ignoreAaa = self.service.ignore(for: self.base.appendingPathComponent("a/aa/aaa"))!

    expect(ignoreBase.filters.count).to(beGreaterThanOrEqualTo(1))
    expect(ignoreBase.filters[back: 0].pattern).to(equal("root-level"))

    expect(ignoreA.filters.count).to(equal(ignoreBase.filters.count + 1))
    expect(ignoreA.filters[back: 0].pattern).to(equal("level-a"))
    expect(ignoreA.filters[back: 1].pattern).to(equal("root-level"))

    expect(ignoreAa).to(be(ignoreA))

    expect(ignoreAaa.filters.count).to(equal(ignoreAa.filters.count + 2))
    expect(ignoreAaa.filters[back: 0].pattern).to(equal("last-level"))
    expect(ignoreAaa.filters[back: 1].pattern).to(equal("level-aaa"))
    expect(ignoreAaa.filters[back: 2].pattern).to(equal("level-a"))
    expect(ignoreAaa.filters[back: 3].pattern).to(equal("root-level"))
  }
}

private extension BidirectionalCollection {
  subscript(back i: Int) -> Element { self[index(endIndex, offsetBy: -(i + 1))] }
}

@MainActor
private final class FakeNvimUrlOpener: NvimUrlOpening {
  enum Call: Equatable {
    case open([URL])
    case openInCurrentTab(URL)
    case openInNewTab([URL])
    case openInHorizontalSplit([URL])
    case openInVerticalSplit([URL])
    case goToLine(Int)
  }

  private(set) var calls: [Call] = []

  func open(urls: [URL]) async {
    self.calls.append(.open(urls))
  }

  func openInCurrentTab(url: URL) async {
    self.calls.append(.openInCurrentTab(url))
  }

  func openInNewTab(urls: [URL]) async {
    self.calls.append(.openInNewTab(urls))
  }

  func openInHorizontalSplit(urls: [URL]) async {
    self.calls.append(.openInHorizontalSplit(urls))
  }

  func openInVerticalSplit(urls: [URL]) async {
    self.calls.append(.openInVerticalSplit(urls))
  }

  func goTo(line: Int) async {
    self.calls.append(.goToLine(line))
  }
}

@MainActor
final class UrlOpeningTest: XCTestCase {
  func testOpenMultipleFilesWithDefaultModeInOrder() async {
    let opener = FakeNvimUrlOpener()
    let file1 = URL(fileURLWithPath: "/tmp/file1.txt")
    let file2 = URL(fileURLWithPath: "/tmp/file2.txt")
    let file3 = URL(fileURLWithPath: "/tmp/file3.txt")

    let urlsToOpen = [file1, file2, file3].toOrderedUrlsToOpen()
    await openUrls(urlsToOpen, using: opener)

    expect(opener.calls).to(equal([
      .open([file1]),
      .open([file2]),
      .open([file3]),
    ]))
  }

  func testOpenMultipleFilesWithAllModes() async {
    let opener = FakeNvimUrlOpener()
    let file1 = URL(fileURLWithPath: "/tmp/a.txt")
    let file2 = URL(fileURLWithPath: "/tmp/b.txt")
    let file3 = URL(fileURLWithPath: "/tmp/c.txt")
    let file4 = URL(fileURLWithPath: "/tmp/d.txt")
    let file5 = URL(fileURLWithPath: "/tmp/e.txt")

    var urlsToOpen = OrderedDictionary<URL, UrlOpenMode>()
    urlsToOpen[file1] = .newTab
    urlsToOpen[file2] = .currentTab
    urlsToOpen[file3] = .horizontalSplit
    urlsToOpen[file4] = .verticalSplit
    urlsToOpen[file5] = .default

    await openUrls(urlsToOpen, using: opener)

    expect(opener.calls).to(equal([
      .openInNewTab([file1]),
      .openInCurrentTab(file2),
      .openInHorizontalSplit([file3]),
      .openInVerticalSplit([file4]),
      .open([file5]),
    ]))
  }

  func testOpenEmptyUrlsIsNoOp() async {
    let opener = FakeNvimUrlOpener()
    await openUrls(OrderedDictionary(), using: opener)
    expect(opener.calls).to(beEmpty())
  }

  func testGoToLineRunsAfterOpeningUrls() async {
    let opener = FakeNvimUrlOpener()
    let file1 = URL(fileURLWithPath: "/tmp/first.txt")
    let file2 = URL(fileURLWithPath: "/tmp/second.txt")

    let urlsToOpen = [file1, file2].toOrderedUrlsToOpen()
    await openUrls(urlsToOpen, using: opener, goToLine: 42)

    expect(opener.calls).to(equal([
      .open([file1]),
      .open([file2]),
      .goToLine(42),
    ]))
  }

  func testGoToLineWithEmptyUrlsStillRuns() async {
    let opener = FakeNvimUrlOpener()
    await openUrls(OrderedDictionary(), using: opener, goToLine: 17)
    expect(opener.calls).to(equal([.goToLine(17)]))
  }

  func testToOrderedUrlsToOpenPreservesOrderAndDeduplicates() {
    let file3 = URL(fileURLWithPath: "/tmp/3.txt")
    let file1 = URL(fileURLWithPath: "/tmp/1.txt")
    let file2 = URL(fileURLWithPath: "/tmp/2.txt")

    let ordered = [file3, file1, file2, file1].toOrderedUrlsToOpen()
    expect(Array(ordered.keys)).to(equal([file3, file1, file2]))
    expect(Array(ordered.values)).to(equal([.default, .default, .default]))
  }
}
