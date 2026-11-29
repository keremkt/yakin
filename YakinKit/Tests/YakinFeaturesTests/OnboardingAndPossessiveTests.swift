import Foundation
import Testing
@testable import YakinFeatures
@testable import YakinKit

@Suite struct OnboardingStepTests {
    let me = Profile(id: UUID(), displayName: "Deniz")
    let partner = Profile(id: UUID(), displayName: "Elif")

    @Test func inviterFlow() {
        var progress = OnboardingStep.Progress()
        #expect(OnboardingStep.current(phase: .pairing(me: me, pendingCouple: nil), progress: progress) == .pair)

        var pending = Couple(id: UUID(), userA: me.id, status: .pending)
        #expect(OnboardingStep.current(phase: .pairing(me: me, pendingCouple: pending), progress: progress) == .startDate)
        pending.relationshipStart = LocalDate(year: 2024, month: 1, day: 1)
        #expect(OnboardingStep.current(phase: .pairing(me: me, pendingCouple: pending), progress: progress) == .notifications)
        progress.notificationsHandled = true
        #expect(OnboardingStep.current(phase: .pairing(me: me, pendingCouple: pending), progress: progress) == .widgetGuide)
        progress.widgetGuideHandled = true
        #expect(OnboardingStep.current(phase: .pairing(me: me, pendingCouple: pending), progress: progress) == .done)
    }

    @Test func joinerSkipsDateWhenPartnerSetIt() {
        let couple = Couple(id: UUID(), userA: partner.id, userB: me.id, status: .active, relationshipStart: LocalDate(year: 2023, month: 5, day: 5))
        #expect(OnboardingStep.current(phase: .paired(me: me, couple: couple, partner: partner), progress: .init()) == .notifications)
    }

    @Test func skippingTheDateMovesOn() {
        let pending = Couple(id: UUID(), userA: me.id, status: .pending)
        #expect(OnboardingStep.current(phase: .pairing(me: me, pendingCouple: pending), progress: .init(startDateHandled: true)) == .notifications)
    }

    @Test func otherPhasesAreDone() {
        #expect(OnboardingStep.current(phase: .signedOut, progress: .init()) == .done)
        #expect(OnboardingStep.current(phase: .loading, progress: .init()) == .done)
    }
}

@Suite struct PossessiveTests {
    @Test(arguments: [
        ("Elif", "Elif'in"), ("Burak", "Burak'ın"), ("Ayşe", "Ayşe'nin"), ("Oğuz", "Oğuz'un"),
        ("Gül", "Gül'ün"), ("Su", "Su'nun"), ("Deniz", "Deniz'in"), ("Ali", "Ali'nin"),
        ("Irmak", "Irmak'ın"), ("İlke", "İlke'nin"), ("Kate", "Kate'nin"), ("Ömür", "Ömür'ün"),
        ("Arda", "Arda'nın"), ("Mert", "Mert'in"), ("Doğa", "Doğa'nın"), ("Can ", "Can'ın"),
    ])
    func turkish(_ name: String, _ expected: String) {
        #expect(Possessive.form(of: name, languageCode: "tr") == expected)
    }

    @Test func english() {
        #expect(Possessive.form(of: "Elif", languageCode: "en") == "Elif's")
        #expect(Possessive.form(of: "James", languageCode: "en") == "James'")
        #expect(Possessive.form(of: "", languageCode: "tr") == "")
    }
}
