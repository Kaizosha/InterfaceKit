import SwiftUI

/// The scene for each feature of the example's subscription, drawn on the square stage `SubscriptionLayout.sceneSize`
/// gives it, in the kit's own grays. Each holds still with Reduce Motion.
struct SubscriptionScene: View {
    let feature: String

    var body: some View {
        switch feature {
        case "nearby": NearbyScene()
        case "pronunciation": PronunciationScene()
        case "transcript": TranscriptScene()
        default: PrivacyScene()
        }
    }
}

nonisolated private enum SceneMetrics {
    static let steppedBack = 0.45
    static let hairline: CGFloat = 1
    static let surface = 0.06
    static let edge = 0.16
    /// Nearby: the phones, the one that speaks in the middle, the rings that leave it, and the pace of the phrases.
    static let phone = CGSize(width: 86, height: 172)
    static let speakingPhone = CGSize(width: 112, height: 224)
    static let phoneCorner: CGFloat = 24
    static let phoneIsland = CGSize(width: 26, height: 7)
    static let phoneSpacing: CGFloat = 12
    static let rings = 3
    static let ringPeriod = 3.6
    static let ringOpacity = 0.22
    static let phrase = Duration.seconds(3)
    static let phraseTravel = 0.45
    /// Pronunciation: the word, its reading, how far a syllable rises as it is said, and the pace of the syllables.
    static let word: CGFloat = 54
    static let reading: CGFloat = 21
    static let rise: CGFloat = 8
    static let unsaid = 0.22
    static let syllable = Duration.seconds(0.42)
    static let wordHold = Duration.seconds(1.3)
    /// The sound under the word: its bars, and how high they stand while it is said and after.
    static let soundBars = 27
    static let soundBar: CGFloat = 4
    static let soundGap: CGFloat = 5
    static let soundHeight: CGFloat = 46
    static let soundRest = 0.1
    /// Transcript: how many lines stand at once, how far apart, and the pace of the words and lines.
    static let lines = 3
    static let lineSpacing: CGFloat = 26
    static let spokenWord = Duration.seconds(0.2)
    static let lineHold = Duration.seconds(1.1)
    /// Privacy: the sound around the lock, how far its bars reach, and how long it stays open and closed.
    static let soundRing: CGFloat = 196
    static let soundRingBars = 72
    static let soundReach: CGFloat = 38
    static let soundRingBar: CGFloat = 3
    static let lock: CGFloat = 60
    static let lockRing: CGFloat = 148
    static let lockRingStroke: CGFloat = 2.5
    static let openHold = Duration.seconds(2)
    static let closing = 0.9
    static let lockedHold = Duration.seconds(2.4)
}

/// Three phones. The one in the middle speaks, rings leave it, and its words arrive on the others in their languages.
private struct NearbyScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phrase = 0
    private static let languages = ["Español", "English", "日本語"]
    private static let phrases = [["Hola a todos", "Hello, everyone", "みなさん、こんにちは"],
                                  ["¿Listos?", "Ready to go?", "準備はいい？"],
                                  ["Nos vemos allí", "See you there", "また後でね"]]

    var body: some View {
        ZStack {
            rings
            HStack(spacing: SceneMetrics.phoneSpacing) {
                ForEach(0..<3, id: \.self) { index in phone(index) }
            }
        }
        .task {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: SceneMetrics.phrase)
                guard !Task.isCancelled else { return }
                phrase = (phrase + 1) % Self.phrases.count
            }
        }
    }

    private func phone(_ index: Int) -> some View {
        let isSpeaking = index == 1
        let size = isSpeaking ? SceneMetrics.speakingPhone : SceneMetrics.phone
        let body = RoundedRectangle(cornerRadius: SceneMetrics.phoneCorner, style: .continuous)
        return VStack(spacing: 8) {
            Capsule()
                .fill(Color.primary.opacity(SceneMetrics.edge))
                .frame(width: SceneMetrics.phoneIsland.width, height: SceneMetrics.phoneIsland.height)
            Spacer(minLength: 0)
            Text(verbatim: Self.languages[index])
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Text(verbatim: Self.phrases[phrase][index])
                .font(isSpeaking ? .headline : .footnote.weight(.semibold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .id(phrase)
                .transition(.blurReplace)
            Spacer(minLength: 0)
            Image(systemName: isSpeaking ? "waveform" : "ear")
                .font(isSpeaking ? .title3 : .footnote)
                .foregroundStyle(isSpeaking ? .primary : .secondary)
                .symbolEffect(.variableColor.iterative.reversing, options: .repeat(.continuous),
                              isActive: isSpeaking && !reduceMotion)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .frame(width: size.width, height: size.height)
        .background(Color.primary.opacity(SceneMetrics.surface), in: body)
        // The rings pass behind the phones.
        .background(Color(uiColor: .systemBackground), in: body)
        .overlay {
            body.strokeBorder(Color.primary.opacity(SceneMetrics.edge * (isSpeaking ? 2 : 1)),
                              lineWidth: SceneMetrics.hairline)
        }
        // The words take a moment to reach the others.
        .animation(.smooth(duration: 0.5).delay(isSpeaking ? 0 : SceneMetrics.phraseTravel), value: phrase)
    }

    private var rings: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate / SceneMetrics.ringPeriod
            Canvas { context, size in
                let first = SceneMetrics.speakingPhone.width / 2, last = size.width / 2
                for ring in 0..<SceneMetrics.rings {
                    let progress = (now + Double(ring) / Double(SceneMetrics.rings)).truncatingRemainder(dividingBy: 1)
                    let radius = first + (last - first) * progress
                    let circle = Path(ellipseIn: CGRect(x: size.width / 2 - radius, y: size.height / 2 - radius,
                                                        width: radius * 2, height: radius * 2))
                    context.stroke(circle, with: .color(.primary.opacity(SceneMetrics.ringOpacity * (1 - progress))),
                                   lineWidth: SceneMetrics.hairline)
                }
            }
        }
    }
}

/// A word said syllable by syllable: each part of it lights up over its reading, above the sound of it.
private struct PronunciationScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var said = 0
    @State private var isSpeaking = false
    private static let words: [[(part: String, reading: String)]] = [
        [("あ", "a"), ("り", "ri"), ("が", "ga"), ("とう", "tō")],
        [("谢", "xiè"), ("谢", "xie")],
        [("감", "gam"), ("사", "sa"), ("합", "ham"), ("니", "ni"), ("다", "da")],
    ]

    var body: some View {
        VStack(spacing: 32) {
            HStack(alignment: .top, spacing: 2) {
                ForEach(Self.words[index].indices, id: \.self) { syllable in
                    let isSaid = reduceMotion || syllable < said
                    VStack(spacing: 4) {
                        Text(verbatim: Self.words[index][syllable].part)
                            .font(.system(size: SceneMetrics.word, weight: .semibold))
                            .opacity(isSaid ? 1 : SceneMetrics.unsaid)
                        Text(verbatim: Self.words[index][syllable].reading)
                            .font(.system(size: SceneMetrics.reading, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .opacity(isSaid ? 1 : 0)
                            .blur(radius: isSaid ? 0 : SceneMetrics.rise / 2)
                            .offset(y: isSaid ? 0 : SceneMetrics.rise)
                    }
                    .fixedSize()
                }
            }
            .id(index)
            .transition(.blurReplace)
            sound
        }
        .task {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: SceneMetrics.syllable)
                for syllable in 1...Self.words[index].count {
                    guard !Task.isCancelled else { return }
                    withAnimation(.smooth) {
                        said = syllable
                        isSpeaking = true
                    }
                    try? await Task.sleep(for: SceneMetrics.syllable)
                }
                guard !Task.isCancelled else { return }
                withAnimation(.smooth(duration: 0.6)) { isSpeaking = false }
                try? await Task.sleep(for: SceneMetrics.wordHold)
                guard !Task.isCancelled else { return }
                withAnimation(.smooth) {
                    said = 0
                    index = (index + 1) % Self.words.count
                }
            }
        }
    }

    private var sound: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            SoundBars(level: isSpeaking ? 1 : SceneMetrics.soundRest,
                      time: timeline.date.timeIntervalSinceReferenceDate)
                .fill(.secondary)
        }
        .frame(width: CGFloat(SceneMetrics.soundBars)
                   * (SceneMetrics.soundBar + SceneMetrics.soundGap) - SceneMetrics.soundGap,
               height: SceneMetrics.soundHeight)
    }
}

/// How loud a drawn sound is at one of its bars, from 0 to 1. Three slow waves that never line up, so it does not repeat.
private nonisolated func loudness(at bar: Int, time: Double) -> Double {
    let place = Double(bar)
    let waves = sin(place * 0.9 + time * 5.1) + sin(place * 0.37 - time * 3.7) + sin(place * 1.7 + time * 7.3)
    return min(max(0.5 + waves / 5, 0.08), 1)
}

private struct SoundBars: Shape {
    var level: Double
    var time: Double

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = SceneMetrics.soundBar, count = SceneMetrics.soundBars
        for bar in 0..<count {
            // Loudest in the middle, as a voice is drawn.
            let share = sin(.pi * (Double(bar) + 0.5) / Double(count))
            let height = max(width, rect.height * level * share * loudness(at: bar, time: time))
            path.addRoundedRect(in: CGRect(x: rect.minX + CGFloat(bar) * (width + SceneMetrics.soundGap),
                                           y: rect.midY - height / 2, width: width, height: height),
                                cornerSize: CGSize(width: width / 2, height: width / 2))
        }
        return path
    }
}

/// The live transcript: each line comes in word by word as it is said, its translation follows, and the lines before it
/// step back.
private struct TranscriptScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var current = 2
    @State private var said = 0
    @State private var isTranslated = false
    private static let script: [(words: [String], translation: String)] = [
        (["Where", "should", "we", "meet?"], "¿Dónde nos vemos?"),
        (["At", "the", "station,", "around", "six."], "En la estación, sobre las seis."),
        (["I’ll", "bring", "the", "tickets."], "Yo llevo las entradas."),
        (["Perfect.", "See", "you", "there!"], "Perfecto. ¡Nos vemos allí!"),
    ]

    var body: some View {
        VStack(spacing: SceneMetrics.lineSpacing) {
            ForEach((current - SceneMetrics.lines + 1)...current, id: \.self) { line in
                row(line)
                    .opacity(line == current ? 1 : SceneMetrics.steppedBack)
                    .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .move(edge: .top))))
            }
        }
        .task {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                for word in 1...line(current).words.count {
                    try? await Task.sleep(for: SceneMetrics.spokenWord)
                    guard !Task.isCancelled else { return }
                    withAnimation(.smooth(duration: 0.35)) { said = word }
                }
                withAnimation(.smooth(duration: 0.5)) { isTranslated = true }
                try? await Task.sleep(for: SceneMetrics.lineHold)
                guard !Task.isCancelled else { return }
                withAnimation(.smooth(duration: 0.55)) {
                    current += 1
                    said = 0
                    isTranslated = false
                }
            }
        }
    }

    private func line(_ index: Int) -> (words: [String], translation: String) { Self.script[index % Self.script.count] }

    private func row(_ index: Int) -> some View {
        let isCurrent = index == current && !reduceMotion
        return VStack(spacing: 4) {
            Text(Duration.seconds(index * 4), format: .time(pattern: .minuteSecond))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.tertiary)
            HStack(spacing: 4) {
                ForEach(line(index).words.indices, id: \.self) { word in
                    let isSaid = !isCurrent || word < said
                    Text(verbatim: line(index).words[word])
                        .opacity(isSaid ? 1 : 0)
                        .blur(radius: isSaid ? 0 : SceneMetrics.rise / 2)
                        .offset(y: isSaid ? 0 : SceneMetrics.rise)
                }
            }
            .font(.title3.weight(.semibold))
            Text(verbatim: line(index).translation)
                .font(.callout)
                .foregroundStyle(.secondary)
                .opacity(!isCurrent || isTranslated ? 1 : 0)
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// Sound all around an open lock. As the lock closes, a ring closes with it and the sound draws in and stays inside.
private struct PrivacyScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isClosed = false

    var body: some View {
        let isLocked = reduceMotion || isClosed
        ZStack {
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                SoundRing(level: isLocked ? 0 : 1, time: timeline.date.timeIntervalSinceReferenceDate)
                    .stroke(.secondary, style: StrokeStyle(lineWidth: SceneMetrics.soundRingBar, lineCap: .round))
            }
            .opacity(isLocked ? SceneMetrics.steppedBack : 1)
            Circle()
                .fill(Color.primary.opacity(SceneMetrics.surface))
                .frame(width: SceneMetrics.lockRing, height: SceneMetrics.lockRing)
            Circle()
                .trim(from: 0, to: isLocked ? 1 : 0)
                .stroke(.primary, style: StrokeStyle(lineWidth: SceneMetrics.lockRingStroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: SceneMetrics.lockRing, height: SceneMetrics.lockRing)
            Image(systemName: isLocked ? "lock.fill" : "lock.open.fill")
                .font(.system(size: SceneMetrics.lock, weight: .light))
                .contentTransition(.symbolEffect(.replace))
        }
        .task {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: SceneMetrics.openHold)
                guard !Task.isCancelled else { return }
                withAnimation(.smooth(duration: SceneMetrics.closing)) { isClosed = true }
                try? await Task.sleep(for: SceneMetrics.lockedHold)
                guard !Task.isCancelled else { return }
                withAnimation(.smooth(duration: SceneMetrics.closing)) { isClosed = false }
            }
        }
    }
}

private struct SoundRing: Shape {
    var level: Double
    var time: Double

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = SceneMetrics.soundRingBars, inner = SceneMetrics.soundRing / 2
        for bar in 0..<count {
            let angle = 2 * Double.pi * Double(bar) / Double(count) - .pi / 2
            // The pattern is the same on both halves, so the ring has no seam where its ends meet.
            let loud = loudness(at: min(bar, count - bar), time: time)
            let reach = SceneMetrics.soundReach * level * loud + 0.5
            let direction = CGPoint(x: cos(angle), y: sin(angle))
            path.move(to: CGPoint(x: rect.midX + direction.x * inner, y: rect.midY + direction.y * inner))
            path.addLine(to: CGPoint(x: rect.midX + direction.x * (inner + reach), y: rect.midY + direction.y * (inner + reach)))
        }
        return path
    }
}
