import SwiftUI
import CheryVehicleSDK

struct LoginView: View {
  @EnvironmentObject private var store: CarStore
  @State private var mode = 0
  @State private var phone = ""
  @State private var password = ""
  @State private var code = ""
  @State private var showSlider = false
  @State private var sliderSession: SliderSession?

  private var canSubmit: Bool {
    guard phone.count == 11 else { return false }
    return mode == 0 ? !password.isEmpty : code.count >= 4
  }

  var body: some View {
    ZStack {
      Theme.heroGradient.ignoresSafeArea()

      VStack(spacing: 0) {
        Spacer(minLength: 24)

        VStack(spacing: 12) {
          ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
              .fill(Color.white.opacity(0.16))
            Image(systemName: "car.side.fill")
              .font(.system(size: 40, weight: .medium))
              .foregroundColor(.white)
          }
          .frame(width: 76, height: 76)

          Text("风云 A9L 远控")
            .font(.system(size: 30, weight: .bold, design: .rounded))
            .foregroundColor(.white)

          Text("安全、清晰、可控的云端车控体验")
            .font(.subheadline)
            .foregroundColor(.white.opacity(0.78))
        }

        Spacer(minLength: 28)

        VStack(spacing: 16) {
          Picker("登录方式", selection: $mode) {
            Text("密码登录").tag(0)
            Text("验证码登录").tag(1)
          }
          .pickerStyle(.segmented)

          VStack(spacing: 12) {
            field(icon: "iphone", title: "手机号") {
              TextField("请输入 11 位手机号", text: $phone)
                .keyboardType(.numberPad)
                .textContentType(.telephoneNumber)
            }

            if mode == 0 {
              field(icon: "lock", title: "密码") {
                SecureField("请输入账号密码", text: $password)
                  .textContentType(.password)
              }
            } else {
              HStack(spacing: 10) {
                field(icon: "number", title: "验证码") {
                  TextField("至少 4 位", text: $code)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                }
                Button(action: requestCode) {
                  Text("获取验证码")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(Theme.accent)
                    .frame(width: 92, height: 52)
                    .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 14))
                }
                .disabled(phone.count != 11 || store.authenticating)
              }
            }
          }

          if !store.errorMessage.isEmpty {
            banner(text: store.errorMessage, color: Theme.red)
          } else if !store.message.isEmpty {
            banner(text: store.message, color: Theme.teal)
          }

          Button(action: submit) {
            ZStack {
              if store.authenticating {
                ProgressView()
                  .tint(.white)
              } else {
                Text("登录")
                  .font(.headline)
              }
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(canSubmit ? Theme.accent : Theme.accent.opacity(0.45),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
          }
          .disabled(!canSubmit || store.authenticating)

          Text("仅用于本人拥有或已合法授权的账号和车辆。\n登录态加密保存在本机 Keychain，不会上传或写入日志。")
            .font(.caption2)
            .foregroundColor(Theme.secondary)
            .multilineTextAlignment(.center)
            .lineSpacing(4)
        }
        .padding(22)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 24, x: 0, y: 12)
        .padding(.horizontal, 20)

        Spacer(minLength: 24)
      }
    }
    .sheet(isPresented: $showSlider) {
      if let session = sliderSession {
        SliderCaptchaView(session: session) { result in
          showSlider = false
          Task { await store.completeSlider(phone: phone, result: result) }
        }
      }
    }
  }

  private func submit() {
    guard canSubmit else { return }
    if mode == 0 {
      Task { await store.loginPassword(phone: phone, password: password) }
    } else {
      Task { await store.loginSMS(phone: phone, code: code) }
    }
  }

  private func requestCode() {
    guard phone.count == 11 else {
      store.errorMessage = "请先输入 11 位手机号"
      return
    }
    do {
      sliderSession = try SliderSession(phone: phone)
      showSlider = true
    } catch {
      store.errorMessage = "手机号格式不正确"
    }
  }

  private func field<Content: View>(icon: String, title: String, @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 8) {
        Image(systemName: icon)
          .font(.system(size: 14, weight: .semibold))
          .foregroundColor(Theme.accent)
        Text(title)
          .font(.caption)
          .foregroundColor(Theme.secondary)
      }
      content()
        .font(.body)
        .foregroundColor(Theme.ink)
        .textInputAutocapitalization(.never)
        .disableAutocorrection(true)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .background(Theme.muted, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
  }

  private func banner(text: String, color: Color) -> some View {
    HStack(alignment: .top, spacing: 8) {
      Image(systemName: color == Theme.red ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
      Text(text)
        .font(.footnote)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .foregroundColor(color)
    .padding(10)
    .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
  }
}
