import SwiftUI

struct ReviewDeckView: View {
    let fixtures: ReviewFixtures
    let eventsSnapshot: NSImage
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                ForEach(["house", "tray.and.arrow.down", "doc.on.clipboard"], id: \.self) { toolbar($0) }
                Spacer()
                toolbar("faceid")
                toolbar("gearshape")
            }.frame(height: 24)
            HStack(spacing: 12) {
                music
                ReviewEventsTile(eventsSnapshot: eventsSnapshot)
                ReviewIndicesView(variant: .cards)
            }
        }
        .padding(20)
        .frame(width: 924, height: 200, alignment: .top)
        .background(Color.black)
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

}

struct ReviewEventsTile: View {
    let eventsSnapshot: NSImage
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Today").font(.system(size: 12, weight: .bold)).foregroundStyle(Color.reviewHex(0x8e8e93))
                .frame(height: 14, alignment: .leading)
            Image(nsImage: eventsSnapshot).resizable()
                .frame(width: 256, height: 78, alignment: .top).clipped()
        }
        .padding(12)
        .frame(width: 280, height: 120)
        .background(Color.reviewHex(0x1c1c1e), in: RoundedRectangle(cornerRadius: 16))
        .clipped()
    }
}

struct ReviewEventsViewport: View {
    var body: some View {
        VStack { EventListView(events: ReviewFixtures.events) }
            .frame(width: 256, height: 78)
            .background(Color.reviewHex(0x1c1c1e))
            .clipped()
    }
}

struct ReviewTodayEventsView: View {
    var body: some View {
        VStack { EventListView(events: ReviewFixtures.events) }
            .padding(20).frame(width: 320 * 2, height: 190)
            .background(Color.black)
            .clipShape(NotchShape(topCornerRadius: 19, bottomCornerRadius: 24))
    }
}
