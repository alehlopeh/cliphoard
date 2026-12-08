import SwiftUI

struct ClipboardList: View {
    @ObservedObject var viewModel: ClipboardViewModel

    var body: some View {
        ScrollViewReader { proxy in
            List(selection: Binding(
                get: { viewModel.selectedItem?.id },
                set: { id in
                    if let id = id, let index = viewModel.items.firstIndex(where: { $0.id == id }) {
                        viewModel.selectItem(at: index)
                    }
                }
            )) {
                ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, item in
                    let isSelected = viewModel.selectedIndices.contains(index)
                    ClipboardRow(
                        item: item,
                        index: index,
                        isSelected: isSelected
                    )
                        .tag(item.id)
                        .id(item.id)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(isSelected ? (viewModel.isCommandHeld ? Color.red : Color.accentColor) : Color.clear)
                        .onTapGesture {
                            viewModel.selectItem(at: index)
                        }
                }

                if viewModel.hasMoreItems {
                    Button(action: {
                        viewModel.loadMore()
                        viewModel.isShowMoreSelected = false
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: 16))
                                .foregroundColor(viewModel.isShowMoreSelected ? .white : .secondary)
                                .frame(width: 28, height: 28)

                            Text("Show more results")
                                .font(.system(size: 13))
                                .foregroundColor(viewModel.isShowMoreSelected ? .white : .accentColor)

                            Spacer()
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowBackground(viewModel.isShowMoreSelected ? Color.accentColor : Color.clear)
                    .id("loadMore")
                }

                Spacer()
                    .frame(height: 40)
                    .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            .defaultScrollAnchor(.top)
            .id(viewModel.sessionId)
            .onChange(of: viewModel.scrollToSelectionToken) {
                if viewModel.selectedIndex < viewModel.items.count {
                    proxy.scrollTo(viewModel.items[viewModel.selectedIndex].id)
                }
            }
            .onChange(of: viewModel.isShowMoreSelected) {
                if viewModel.isShowMoreSelected && viewModel.hasMoreItems {
                    proxy.scrollTo("loadMore")
                }
            }
        }
    }
}
