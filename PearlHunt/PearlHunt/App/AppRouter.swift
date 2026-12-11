import SwiftUI

struct AppRouter: View {

    @Environment(SessionStore.self)
    private var session

    @State private var reviewsStore =
        ReviewsStore()

    var body: some View {

        ZStack {

            switch session.state {

            case .loading:

                SplashView()

            case .signedOut:

                SimpleAuthView()

            case .signedIn(let user):

                RoleTabView(role: user.role)
                    .environment(reviewsStore)
            }
        }
        .animation(
            .smooth(duration: 0.35),
            value: session.stateKey
        )
    }
}

#Preview {

    AppRouter()
        .environment(SessionStore())
}
