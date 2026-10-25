import SwiftUI

struct ReviewDeckView: View {
    enum Variant: String { case deck, listening, speaking, indices, glass }
    let variant: Variant
    let fixtures: ReviewFixtures
    var frame: Int = 0
    private let grey = Color.reviewHex(0x8e8e93)
    private let tile = Color.reviewHex(0x1c1c1e)

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                ForEach(["house", "tray.and.arrow.down", "doc.on.clipboard", "timer"], id: \.self) { toolbar($0) }
                Spacer()
                toolbar("faceid")
                toolbar("gearshape")
            }
            .frame(height: 24)
            HStack(spacing: 12) {
                music
                calendar
                if variant == .indices { indices } else { weather }
                if variant == .listening || variant == .speaking { archie } else { apps }
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 20)
        .padding(.bottom, 20)
        .frame(width: 900, height: 200, alignment: .top)
        .background {
            if variant == .glass {
                Image(nsImage: fixtures.wallpaper).resizable().scaledToFill()
                    .frame(width: 900, height: 200).clipped().blur(radius: 24)
                    .overlay(Color.black.opacity(0.6))
            } else { Color.black }
        }
        .clipShape(NotchShape(topCornerRadius: 19, bottomCornerRadius: 24))
        .foregroundStyle(.white)
    }

    private func toolbar(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
            .frame(width: 24, height: 24).background(Color.reviewHex(0x2c2c2e), in: Circle())
    }

    private var music: some View {
        ZStack {
            Image(nsImage: fixtures.album).resizable().scaledToFill().frame(width: 300, height: 120).clipped()
            Color.black.opacity(0.32)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Image(nsImage: fixtures.album).resizable().scaledToFill()
                        .frame(width: 24, height: 24).clipShape(RoundedRectangle(cornerRadius: 4))
                    Text(ReviewFixtures.artist).font(.system(size: 12, weight: .semibold))
                    Spacer(minLength: 0)
                    Image(systemName: "heart.fill").font(.system(size: 12))
                }
                Text(ReviewFixtures.title).font(.system(size: 17, weight: .bold))
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.25))
                    Capsule().fill(.white.opacity(0.7)).frame(width: 164)
                }.frame(height: 3)
                HStack { Text("1:24"); Spacer(); Text("−2:18") }
                    .font(.system(size: 8, weight: .semibold))
                HStack(spacing: 12) {
                    ForEach(["backward.fill", "pause.fill", "forward.fill"], id: \.self) { symbol in
                        Image(systemName: symbol).font(.system(size: 11, weight: .bold))
                            .frame(width: 28, height: 28).background(.white.opacity(0.2), in: Circle())
                    }
                }.frame(maxWidth: .infinity)
            }.padding(10)
        }.frame(width: 300, height: 120).clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var calendar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text("Sat").foregroundStyle(Color.reviewHex(0xff453a))
                Text("Oct")
            }.font(.system(size: 20, weight: .bold))
            Text("25").font(.system(size: 56, weight: .bold))
        }.frame(width: 120, height: 120).background(tile, in: RoundedRectangle(cornerRadius: 16))
    }

    private var weather: some View {
        VStack(alignment: .leading, spacing: 2) {
            (Text("24° ").foregroundColor(.white) + Text("now in").foregroundColor(grey))
            (Text("Singapore ").foregroundColor(.white) + Text("feels ").foregroundColor(grey) + Text("29°").foregroundColor(.white))
            HStack(spacing: 6) {
                Text("Partly Cloudy").foregroundStyle(grey)
                Image(systemName: "cloud.sun").font(.system(size: 22, weight: .bold))
            }
        }.font(.system(size: 22, weight: .bold))
            .frame(width: 232, alignment: .leading).frame(width: 260, height: 120)
            .background(tile, in: RoundedRectangle(cornerRadius: 16))
    }

    private var apps: some View {
        VStack(spacing: 8) {
            ForEach(0..<2) { row in
                HStack(spacing: 8) {
                    ForEach(0..<2) { col in
                        Image(nsImage: fixtures.apps[row * 2 + col]).resizable().scaledToFit().frame(width: 44, height: 44)
                    }
                }
            }
        }.frame(width: 120, height: 120).background(tile, in: RoundedRectangle(cornerRadius: 16))
    }

    private var archie: some View {
        VStack(spacing: 10) {
            Image(nsImage: variant == .speaking ? fixtures.speaking[frame] : fixtures.listening[frame])
                .resizable().scaledToFit().frame(width: 96, height: 48)
            Text(variant == .speaking ? "Speaking" : "Listening")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.reviewHex(variant == .speaking ? 0x38bdf8 : 0xb9a7ff))
        }.frame(width: 120, height: 120).background(tile, in: RoundedRectangle(cornerRadius: 16))
    }

    private var indices: some View {
        VStack(spacing: 8) {
            ForEach(0..<ReviewFixtures.indices.count, id: \.self) { i in
                let item = ReviewFixtures.indices[i]
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.0).font(.system(size: 12, weight: .bold)).foregroundStyle(grey).frame(width: 55, alignment: .leading)
                    Text(item.1).font(.system(size: 20, weight: .bold)).monospacedDigit().frame(maxWidth: .infinity, alignment: .trailing)
                    Text(item.2).font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.reviewHex(item.3 ? 0x30d158 : 0xff453a))
                }
            }
        }.padding(.horizontal, 12).frame(width: 260, height: 120)
            .background(tile, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct ReviewClosedView: View {
    let frame: NSImage
    let closedSize: CGSize
    var body: some View {
        HStack(spacing: 0) {
            Image(nsImage: frame).resizable().scaledToFit().frame(width: 76, height: closedSize.height - 8)
                .frame(width: 90)
            Color.clear.frame(width: closedSize.width)
            Text("Listening").font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.reviewHex(0xb9a7ff)).frame(width: 90)
        }
        .frame(width: closedSize.width + 180, height: closedSize.height)
        .background(Color.black)
        .clipShape(NotchShape(topCornerRadius: 6, bottomCornerRadius: 14))
    }
}
