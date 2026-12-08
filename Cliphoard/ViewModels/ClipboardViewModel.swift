import SwiftUI
import Combine

class ClipboardViewModel: ObservableObject {
    @Published var items: [ClipboardItem] = []
    @Published var selectedItem: ClipboardItem?
    @Published var selectionFromKeyboard: Bool = false
    @Published var searchText: String = ""
    @Published var selectedIndex: Int = 0
    @Published var selectedIndices: Set<Int> = [0]
    @Published var hasMoreItems: Bool = false
    @Published var isShowMoreSelected: Bool = false
    @Published var scrollToSelectionToken: Int = 0
    @Published var isCommandHeld: Bool = false

    let sessionId = UUID()
    private var anchorIndex: Int = 0

    var onDismiss: (() -> Void)?
    var onPaste: ((ClipboardItem) -> Void)?
    var onPasteMultiple: (([ClipboardItem]) -> Void)?

    private let store: ClipboardStore
    private let pageSize = 10
    private var cancellables = Set<AnyCancellable>()

    init(store: ClipboardStore) {
        self.store = store
        loadItems()

        $searchText
            .debounce(for: .milliseconds(150), scheduler: RunLoop.main)
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.loadItems()
            }
            .store(in: &cancellables)
    }

    func loadItems() {
        do {
            let fetchedItems: [ClipboardItem]
            if searchText.isEmpty {
                fetchedItems = try store.fetchAll(limit: pageSize + 1)
            } else {
                fetchedItems = try store.search(query: searchText, limit: pageSize + 1)
            }
            hasMoreItems = fetchedItems.count > pageSize
            items = Array(fetchedItems.prefix(pageSize))
            selectedIndex = 0
            selectedIndices = items.isEmpty ? [] : [0]
            anchorIndex = 0
            isShowMoreSelected = false
            selectedItem = items.isEmpty ? nil : items[0]
            if !items.isEmpty { scrollToSelectionToken += 1 }
        } catch {
            print("Failed to load items: \(error)")
        }
    }

    func loadMore() {
        do {
            let offset = items.count
            let fetchedItems: [ClipboardItem]
            if searchText.isEmpty {
                fetchedItems = try store.fetchAll(limit: pageSize + 1, offset: offset)
            } else {
                fetchedItems = try store.search(query: searchText, limit: pageSize + 1, offset: offset)
            }
            hasMoreItems = fetchedItems.count > pageSize
            let firstNewIndex = items.count
            items.append(contentsOf: fetchedItems.prefix(pageSize))
            if firstNewIndex < items.count {
                selectItem(at: firstNewIndex)
            }
        } catch {
            print("Failed to load more items: \(error)")
        }
    }

    func selectItem(at index: Int, scroll: Bool = false, extendSelection: Bool = false) {
        guard index >= 0 && index < items.count else { return }
        isShowMoreSelected = false
        selectionFromKeyboard = scroll
        selectedIndex = index
        selectedItem = items[index]

        if extendSelection {
            let range = anchorIndex <= index ? anchorIndex...index : index...anchorIndex
            selectedIndices = Set(range)
        } else {
            selectedIndices = [index]
            anchorIndex = index
        }

        if scroll {
            scrollToSelectionToken += 1
        }
    }

    func moveSelection(by offset: Int, extendSelection: Bool = false) {
        if isShowMoreSelected {
            if offset < 0 {
                isShowMoreSelected = false
                selectItem(at: items.count - 1, scroll: true, extendSelection: extendSelection)
            } else if offset > 0 {
                loadMore()
            }
            return
        }

        let newIndex = selectedIndex + offset
        if newIndex >= items.count && hasMoreItems {
            loadMore()
        } else {
            selectItem(at: max(0, min(items.count - 1, newIndex)), scroll: true, extendSelection: extendSelection)
        }
    }

    func pasteSelected() {
        if isShowMoreSelected {
            loadMore()
            isShowMoreSelected = false
            return
        }

        if selectedIndices.count > 1 {
            let sortedIndices = selectedIndices.sorted()
            let selectedItems = sortedIndices.compactMap { index -> ClipboardItem? in
                guard index >= 0 && index < items.count else { return nil }
                return items[index]
            }
            onPasteMultiple?(selectedItems)
        } else {
            guard let item = selectedItem else { return }
            onPaste?(item)
        }
    }

    func pasteItem(at index: Int) {
        guard index >= 0 && index < items.count else { return }
        onPaste?(items[index])
    }

    func dismiss() {
        onDismiss?()
    }

    func deleteSelected() {
        guard let item = selectedItem else { return }
        let previousIndex = selectedIndex
        do {
            try store.delete(item)
            loadItems()
            if !items.isEmpty {
                selectItem(at: min(previousIndex, items.count - 1), scroll: true)
            }
        } catch {
            print("Failed to delete item: \(error)")
        }
    }
}
