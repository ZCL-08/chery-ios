import SwiftUI

struct LoginView: View {
  @EnvironmentObject private var store: CarStore
  @State private var phone = ""
  @State private var password = ""

  var body: some View {
    NavigationView {
      Form {
        Section(header: Text("账号")) {
          TextField("手机号", text: $phone)
            .keyboardType(.numberPad)
            .textContentType(.telephoneNumber)
          SecureField("密码", text: $password)
            .textContentType(.password)
        }

        Section {
          Button {
            Task { await store.login(phone: phone, password: password) }
          } label: {
            HStack {
              Spacer()
              if store.busy {
                ProgressView()
              } else {
                Text("登录")
              }
              Spacer()
            }
          }
          .disabled(phone.count != 11 || password.isEmpty || store.busy)
        }

        if !store.message.isEmpty {
          Section {
            Text(store.message)
              .foregroundColor(.red)
          }
        }
      }
      .navigationTitle("Chery")
    }
  }
}
