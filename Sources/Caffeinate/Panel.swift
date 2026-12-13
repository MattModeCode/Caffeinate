import SwiftUI

struct Panel: View {
    @ObservedObject var session: Session
    @State private var duration = DurationInput()
    @AppStorage("keepDisplayOn") private var display = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: String?

    nonisolated static let size = CGSize(width: 360, height: 462)

    nonisolated static func placement(in visible: CGRect, below anchor: CGRect) -> CGRect {
        let area = visible.insetBy(dx: 8, dy: 8)
        let scale = min(1, area.width / size.width, area.height / size.height)
        let width = floor(size.width * scale)
        let height = floor(size.height * scale)
        let x = min(max((anchor.midX - width / 2).rounded(), area.minX), area.maxX - width)
        let top = anchor.midY > visible.midY ? min(area.maxY, anchor.minY - 8) : area.maxY
        return CGRect(x: x, y: max(area.minY, top - height), width: width, height: height)
    }

    var body: some View {
        VStack(spacing: 0) {
            Night().overlay(alignment: .top) { header }
            Group {
                if session.isRunning {
                    countdown
                } else {
                    setup
                }
            }
            .frame(height: 216)
            Button(action: performAction) {
                Label(session.isRunning ? "Stop session" : "Start session",
                      systemImage: session.isRunning ? "stop.fill" : "play.fill")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
            }
            .buttonStyle(StartStyle())
            .disabled(!session.isRunning && duration.seconds == nil)
            .keyboardShortcut(.defaultAction)
        }
        .padding(.bottom, 20)
        .padding(.horizontal, 20)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color.ink)
        .foregroundStyle(Color.cream)
        .tint(Color.peach)
        .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 21, style: .continuous)
            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        .preferredColorScheme(.dark)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: session.isRunning)
    }

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "cup.and.saucer.fill").font(.title2).foregroundStyle(Color.peach)
            Text("Caffeinate").font(.system(size: 22, weight: .bold, design: .rounded))
            Spacer()
            Menu {
                Button("Quit Caffeinate") { NSApp.terminate(nil) }.keyboardShortcut("q")
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 19))
                    .frame(width: 30, height: 30)
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("More options")
        }
        .padding(.horizontal, 20).padding(.top, 13)
    }

    private var setup: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                field("Days", $duration.days, 99)
                field("Hours", $duration.hours, 23)
                field("Minutes", $duration.minutes, 59)
            }
            .padding(.top, 8)
            HStack(spacing: 8) {
                ForEach([15, 30, 60, 120], id: \.self) { minutes in
                    let selected = duration.seconds == minutes * 60
                    Button {
                        focused = nil
                        duration = DurationInput(hours: String(format: "%02d", minutes/60),
                                                 minutes: String(format: "%02d", minutes%60))
                    } label: {
                        Text(minutes < 60 ? "\(minutes) min" : "\(minutes/60) hr")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(selected ? Color.peach : Color.muted)
                            .frame(maxWidth: .infinity).frame(height: 30)
                            .background(selected ? Color.peach.opacity(0.12) : Color(0x2C2840), in: Capsule())
                            .overlay(Capsule().strokeBorder(selected ? Color.peach.opacity(0.7) : .clear))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }.padding(.top, 14)
            Group {
                if duration.seconds == nil {
                    Text([duration.days, duration.hours, duration.minutes].allSatisfy { Int($0.isEmpty ? "0" : $0) == 0 }
                         ? "Enter at least one minute." : "Days 0–99 · Hours 0–23 · Minutes 0–59")
                } else if let error = session.error {
                    Text(error)
                } else {
                    Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1)
                }
            }.font(.callout).foregroundStyle(Color.peach).frame(height: 32)
            HStack {
                Label("Keep display awake", systemImage: "display")
                    .accessibilityHidden(true)
                Spacer()
                Toggle("Keep display awake", isOn: $display)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            .padding(.horizontal, 4)
            .font(.system(size: 14, weight: .medium))
            .help("Also prevent the screen from going to sleep during this session.")
            Spacer(minLength: 0)
        }
    }

    private func field(_ title: String, _ value: Binding<String>, _ limit: Int) -> some View {
        let valid = DurationInput.component(value.wrappedValue, limit: limit) != nil
        return HStack(spacing: 0) {
            VStack(spacing: 1) {
                TextField("00", text: value)
                    .textFieldStyle(.plain)
                    .font(.system(size: 32, weight: .semibold, design: .rounded).monospacedDigit())
                    .multilineTextAlignment(.center)
                    .accessibilityLabel(title)
                    .accessibilityHint("0 to \(limit)")
                    .focused($focused, equals: title)
                    .onSubmit { if duration.seconds != nil { performAction() } }
                    .onChange(of: focused) { previous, _ in
                        if previous == title, let n = DurationInput.component(value.wrappedValue, limit: limit) {
                            value.wrappedValue = String(format: "%02d", n)
                        }
                    }
                Text(title).font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.muted).accessibilityHidden(true)
            }.padding(.leading, 5)
            VStack(spacing: 0) {
                ForEach([1,-1], id: \.self) { step in
                    Button {
                        focused = nil
                        let n = DurationInput.component(value.wrappedValue, limit: limit) ?? 0
                        value.wrappedValue = String(format: "%02d", (n + step + limit + 1) % (limit + 1))
                    } label: {
                        Image(systemName: step > 0 ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.muted)
                            .frame(width: 28, height: 31)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(step > 0 ? "Increase" : "Decrease") \(title.lowercased())")
                }
            }.padding(.trailing, 4)
        }
        .frame(height: 78)
        .background(Color(0x2B273F), in: RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15)
            .stroke(!valid || focused == title ? Color.peach : Color.white.opacity(0.09)))
        .help("\(title) (0–\(limit))")
    }

    private var countdown: some View {
        let end = Date().addingTimeInterval(Double(session.remaining))
        let seconds = session.remaining
        let days = seconds / 86400
        let time = String(format: "%02d:%02d:%02d", seconds/3600%24, seconds/60%60, seconds%60)
        return VStack(spacing: 12) {
            Label("Awake until " + end.formatted(date: days > 0 || !Calendar.current.isDateInToday(end) ? .abbreviated : .omitted,
                                                  time: .shortened), systemImage: "sun.max.fill")
                .font(.headline).foregroundStyle(Color.peach)
            Text(days > 0 ? "\(days)d \(time)" : time)
                .font(.system(size: days > 0 ? 44 : 54, weight: .semibold, design: .rounded).monospacedDigit())
                .contentTransition(.numericText(countsDown: true))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: seconds)
                .accessibilityLabel(Duration.seconds(seconds).formatted(.units(allowed: [.days,.hours,.minutes,.seconds], width: .wide)))
            ProgressView(value: Double(session.remaining), total: Double(max(1, session.total)))
                .progressViewStyle(.linear)
                .accessibilityLabel("Time remaining")
            Label(session.display ? "Display stays awake" : "Display can sleep",
                  systemImage: session.display ? "display" : "moon.stars")
                .foregroundStyle(Color.muted).font(.system(size: 14, weight: .medium))
        }
    }

    private func performAction() {
        focused = nil
        if session.isRunning {
            session.stop()
        } else if let seconds = duration.seconds {
            session.start(seconds: seconds, display: display)
        }
    }
}

private struct StartStyle: ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color(0x321E23))
            .background(LinearGradient(colors: [Color(0xFFC28C), .peach], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 14))
            .opacity(!enabled ? 0.4 : configuration.isPressed ? 0.8 : 1)
    }
}
