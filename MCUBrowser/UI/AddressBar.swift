import SwiftUI

struct AddressBar: View {
    @ObservedObject var model: BrowserViewModel
    let policy: BrowserPolicy
    @FocusState private var isEditing: Bool

    private var isSecureConnection: Bool {
        model.currentURL?.scheme?.lowercased() == "https"
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isSecureConnection ? "lock.fill" : "lock.open")
                .font(.footnote)
                .foregroundStyle(isSecureConnection ? Color.green : Color.orange)

            TextField("Enter address", text: $model.addressText)
                .focused($isEditing)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .onSubmit {
                    model.submitAddress(policy: policy)
                    isEditing = false
                }

            if isEditing {
                Button("Cancel") {
                    isEditing = false
                    if let url = model.currentURL {
                        model.addressText = url.absoluteString
                    }
                }
                .font(.callout)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
