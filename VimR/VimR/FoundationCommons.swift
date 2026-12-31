/**
 * Tae Won Ha - http://taewon.de - @hataewon
 * See LICENSE
 */

import Foundation
import OrderedCollections
import os

enum UrlOpenMode: Equatable, Sendable {
  case `default`
  case currentTab
  case newTab
  case horizontalSplit
  case verticalSplit
}

protocol NvimUrlOpening: AnyObject {
  @MainActor func open(urls: [URL]) async
  @MainActor func openInCurrentTab(url: URL) async
  @MainActor func openInNewTab(urls: [URL]) async
  @MainActor func openInHorizontalSplit(urls: [URL]) async
  @MainActor func openInVerticalSplit(urls: [URL]) async
  @MainActor func goTo(line: Int) async
}

@MainActor
func openUrls(
  _ urls: OrderedDictionary<URL, UrlOpenMode>,
  using target: NvimUrlOpening,
  goToLine: Int? = nil
) async {
  for (url, mode) in urls {
    switch mode {
    case .default: await target.open(urls: [url])
    case .currentTab: await target.openInCurrentTab(url: url)
    case .newTab: await target.openInNewTab(urls: [url])
    case .horizontalSplit: await target.openInHorizontalSplit(urls: [url])
    case .verticalSplit: await target.openInVerticalSplit(urls: [url])
    }
  }

  if let goToLine {
    await target.goTo(line: goToLine)
  }
}

extension Sequence where Element == URL {
  func toOrderedUrlsToOpen(mode: UrlOpenMode = .default) -> OrderedDictionary<URL, UrlOpenMode> {
    OrderedDictionary(self.map { ($0, mode) }, uniquingKeysWith: { _, latest in latest })
  }
}

extension URL {
  var direntType: Int16 {
    if self.isRegularFile { return Int16(DT_REG) }
    if self.hasDirectoryPath { return Int16(DT_DIR) }

    return Int16(DT_UNKNOWN)
  }
}
