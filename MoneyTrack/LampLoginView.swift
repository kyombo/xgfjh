import SwiftUI

struct Trapezoid: Shape {
    var inset: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + inset, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct LampLoginView: View {
    @EnvironmentObject var store: AppStore
    @State private var lampOn = false
    @State private var idx = 0
    @State private var username = ""
    @State private var password = ""
    @State private var creating = false
    @State private var message = ""
    @State private var remember = false
    @State private var swing = false
    @State private var pull: CGFloat = 0
    @FocusState private var focused: Bool

    private let back = Color(red: 17.0 / 255, green: 23.0 / 255, blue: 28.0 / 255)
    private let gold = Color(red: 201.0 / 255, green: 162.0 / 255, blue: 74.0 / 255)

    private var lampColor: RGB { Lamp.palette[idx] }

    var body: some View {
        ZStack {
            Color(red: 9.0 / 255, green: 12.0 / 255, blue: 16.0 / 255).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    scene.frame(height: 340)
                    formCard
                }
                .padding(.bottom, 30)
            }
        }
        .onAppear {
            let saved = store.accent
            idx = Lamp.nearest(to: saved)
            if let u = UserDefaults.standard.string(forKey: "rememberedUser"), !u.isEmpty {
                username = u
                remember = true
            }
            withAnimation(.easeInOut(duration: 1.7).repeatForever(autoreverses: true)) { swing = true }
        }
    }

    // MARK: lamp
    private var scene: some View {
        ZStack(alignment: .top) {
            // light cone
            Trapezoid(inset: 38)
                .fill(LinearGradient(colors: [lampColor.color.opacity(lampOn ? 0.40 : 0), Color.clear], startPoint: .top, endPoint: .bottom))
                .frame(width: 300, height: 250)
                .offset(y: 100)
            // glow
            Circle()
                .fill(RadialGradient(colors: [lampColor.color.opacity(lampOn ? 0.55 : 0), Color.clear], center: .center, startRadius: 0, endRadius: 150))
                .frame(width: 300, height: 300)
                .offset(y: 20)
            VStack(spacing: 0) {
                Rectangle().fill(Color(white: 0.25)).frame(width: 3, height: 50)
                ZStack(alignment: .bottom) {
                    Trapezoid(inset: 34)
                        .fill(LinearGradient(colors: [Color(white: 0.30), Color(white: 0.09)], startPoint: .top, endPoint: .bottom))
                        .frame(width: 150, height: 66)
                    Ellipse()
                        .fill(lampOn ? lampColor.mixed(with: RGB(r: 255, g: 255, b: 255), 0.55).color : Color(white: 0.25))
                        .frame(width: 70, height: 14)
                        .offset(y: 4)
                }
            }
            // pull cord
            VStack(spacing: 0) {
                Rectangle().fill(gold).frame(width: 2, height: 70 + pull)
                Circle().fill(gold).frame(width: 16, height: 16)
            }
            .rotationEffect(.degrees(swing ? 4 : -4), anchor: .top)
            .offset(x: 56, y: 104)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in pull = min(30, max(0, v.translation.height)) }
                    .onEnded { v in
                        if v.translation.height > 14 || abs(v.translation.height) < 4 { pullCord() }
                        withAnimation(.spring()) { pull = 0 }
                    }
            )
            // colour dots
            HStack(spacing: 16) {
                ForEach(0..<Lamp.palette.count, id: \.self) { i in
                    Circle()
                        .fill(Lamp.palette[i].color)
                        .frame(width: 22, height: 22)
                        .overlay(Circle().stroke(Color.white.opacity(lampOn && i == idx ? 0.9 : 0), lineWidth: 2))
                        .onTapGesture { idx = i; lampOn = true }
                }
            }
            .offset(y: 300)
        }
    }

    private func pullCord() {
        withAnimation(.easeInOut(duration: 0.25)) {
            if !lampOn { lampOn = true } else { idx = (idx + 1) % Lamp.palette.count }
        }
    }

    // MARK: form
    private var formCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("MONEYTRACK").font(.system(size: 11, weight: .bold)).foregroundColor(.gray)
            Text(creating ? "Create account" : "Welcome").font(.system(size: 30, weight: .light)).foregroundColor(.white)
            Text(creating ? "Choose a username and password" : "Sign in to your account").font(.system(size: 14)).foregroundColor(.gray)

            Text("USERNAME").font(.system(size: 11, weight: .bold)).foregroundColor(.gray)
            TextField("", text: $username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused)
                .padding(12)
                .foregroundColor(.white)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            Text("PASSWORD").font(.system(size: 11, weight: .bold)).foregroundColor(.gray)
            SecureField("", text: $password)
                .focused($focused)
                .padding(12)
                .foregroundColor(.white)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            Toggle("Remember username", isOn: $remember)
                .foregroundColor(.gray)
                .tint(lampColor.color)

            if !message.isEmpty {
                Text(message).font(.system(size: 13)).foregroundColor(Color(red: 248.0 / 255, green: 113.0 / 255, blue: 113.0 / 255))
            }

            PrimaryButton(title: creating ? "Create account" : "Sign in", color: lampColor.color) { submit() }

            Button(creating ? "I already have an account" : "Create a new account") {
                creating.toggle()
                message = ""
            }
            .font(.system(size: 14))
            .foregroundColor(lampColor.color)
            .frame(maxWidth: .infinity)

            Text("Pull the cord (or tap a colour) - the colour you leave the lamp on becomes the colour of the whole app.")
                .font(.system(size: 12)).foregroundColor(.gray)
        }
        .padding(22)
        .background(back)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 18)
        .onChange(of: focused) { f in if f { withAnimation { lampOn = true } } }
    }

    private func submit() {
        message = ""
        if lampOn { store.setAccent(lampColor) }
        let err: String? = creating ? store.createAccount(username, password) : store.signIn(username, password)
        if let e = err {
            message = e
            return
        }
        UserDefaults.standard.set(remember ? username.trimmingCharacters(in: .whitespaces) : "", forKey: "rememberedUser")
        password = ""
    }
}
