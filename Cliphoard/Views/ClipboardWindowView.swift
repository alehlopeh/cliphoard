import SwiftUI

struct ClipboardWindowView: View {
    @ObservedObject var viewModel: ClipboardViewModel
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SearchBar(text: $viewModel.searchText, onSearch: viewModel.loadItems, onSubmit: viewModel.pasteSelected)
                .focused($isSearchFocused)

            Divider()

            HSplitView {
                ClipboardList(viewModel: viewModel)
                    .frame(minWidth: 250, maxWidth: 350)

                PreviewPanel(item: viewModel.selectedItem, isShowMoreSelected: viewModel.isShowMoreSelected, selectedCount: viewModel.selectedIndices.count)
                    .frame(minWidth: 300)
            }
        }
        .background(VisualEffectView(material: .hudWindow, blendingMode: .behindWindow))
        .cornerRadius(10)
        .onAppear {
            isSearchFocused = true
        }
        .onExitCommand {
            viewModel.dismiss()
        }
    }
}

struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
