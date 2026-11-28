import Foundation
import Testing
@testable import YakinFeatures
@testable import YakinKit

@MainActor
private func makeSession(backend: InMemoryBackend = InMemoryBackend(), widgets: RecordingWidgetSync = RecordingWidgetSync()) -> (SessionModel, InMemoryBackend, RecordingWidgetSync) {
    (SessionModel(backend: backend, widgets: widgets), backend, widgets)
}

private let elif = Profile(id: UUID(uuidString: "00000000-0000-0000-0000-0000000000E1")!, displayName: "Elif")

@MainActor
@Suite struct SessionFlowTests {
    @Test func onboardingToPairedUpdatesTheWidgetAtEachStep() async throws {
        let (session, backend, widgets) = makeSession()
        await session.refresh()
        #expect(session.phase == .signedOut)

        await session.signIn(idToken: "token", nonce: "nonce")
        guard case .needsProfile = session.phase else { Issue.record("expected needsProfile, got \(session.phase)"); return }

        await session.createProfile(name: "  Deniz ")
        #expect(session.me?.displayName == "Deniz")
        guard case .pairing(_, nil) = session.phase else { Issue.record("expected pairing"); return }
        #expect(widgets.snapshot?.pairing == .unpaired)

        let pairing = PairingModel(session: session)
        await pairing.loadInvite()
        #expect(pairing.invite.map { InviteCode.isValid($0.code) } == true)
        #expect(session.couple?.status == .pending)
        #expect(widgets.snapshot?.pairing == .waitingForPartner)

        await pairing.setRelationshipStart(LocalDate(year: 2024, month: 2, day: 14)!, timeZone: TimeZone(identifier: "Europe/Berlin")!)
        #expect(session.couple?.relationshipStart == LocalDate(year: 2024, month: 2, day: 14))
        #expect(session.couple?.timeZoneIdentifier == "Europe/Berlin")
        #expect(widgets.snapshot?.relationshipStart == LocalDate(year: 2024, month: 2, day: 14), "counter shows while waiting")

        await backend.simulatePartnerJoined(elif)
        await session.refresh()
        #expect(session.partner == elif)
        #expect(widgets.snapshot?.pairing == .paired)
        #expect(widgets.snapshot?.partner?.displayName == "Elif")

        await backend.simulatePartnerPost(kind: .note, caption: "Akşam ararım 🌙")
        let reloadsBefore = widgets.reloadCount
        await session.refresh()
        #expect(session.latestPartnerPost?.caption == "Akşam ararım 🌙")
        #expect(widgets.snapshot?.latestPartnerPost?.caption == "Akşam ararım 🌙")
        #expect(widgets.reloadCount == reloadsBefore + 1)

        // Nothing changed: no extra widget reload (reloads are budgeted).
        await session.refresh()
        #expect(widgets.reloadCount == reloadsBefore + 1)
    }

    @Test func rejectsInvalidNames() async {
        let (session, _, _) = makeSession()
        await session.signIn(idToken: "t", nonce: "n")
        await session.createProfile(name: "   ")
        #expect(session.errorKey == "onboarding.name.invalid")
        await session.createProfile(name: String(repeating: "a", count: 41))
        #expect(session.errorKey == "onboarding.name.invalid")
        guard case .needsProfile = session.phase else { Issue.record("still needs a profile"); return }
    }

    @Test func networkErrorsSurfaceAsKeys() async {
        let (session, backend, _) = makeSession()
        await session.signIn(idToken: "t", nonce: "n")
        await backend.setFailNext(URLError(.notConnectedToInternet))
        await session.refresh()
        #expect(session.errorKey == "error.network")
    }

    @Test func photoFromPartnerGetsThumbnailDownloadedForTheWidget() async throws {
        let (session, backend, widgets) = try await pairedSession()
        let post = try #require(await backend.simulatePartnerPost(kind: .photo, caption: nil))
        await session.refresh()
        let summary = try #require(widgets.snapshot?.latestPartnerPost)
        #expect(summary.id == post.id)
        let fileName = try #require(summary.thumbnailFileName)
        #expect(widgets.thumbnails[fileName] == Data("partner-thumb".utf8))
    }

    @Test func thumbnailFromExtensionIsNotDownloadedAgain() async throws {
        let (session, backend, widgets) = try await pairedSession()
        let post = try #require(await backend.simulatePartnerPost(kind: .photo, caption: nil))
        // The notification extension already stored it.
        var snapshot = try #require(widgets.snapshot)
        snapshot.latestPartnerPost = post.summary(thumbnailFileName: "from-nse.jpg")
        widgets.save(snapshot)
        await session.refresh()
        #expect(widgets.snapshot?.latestPartnerPost?.thumbnailFileName == "from-nse.jpg")
        #expect(widgets.thumbnails.isEmpty)
    }

    @Test func coupleEndedPushResetsWidgetAndPhase() async throws {
        let (session, backend, widgets) = try await pairedSession()
        try await backend.endCouple()
        await session.handle(.coupleEnded(coupleID: UUID()))
        guard case .pairing(_, nil) = session.phase else { Issue.record("expected pairing, got \(session.phase)"); return }
        #expect(widgets.snapshot?.pairing == .unpaired)
        #expect(widgets.snapshot?.latestPartnerPost == nil)
    }

    @Test func signOutClearsWidget() async throws {
        let (session, _, widgets) = try await pairedSession()
        await session.signOut()
        #expect(session.phase == .signedOut)
        #expect(widgets.snapshot == nil)
    }
}

/// Signs in as Deniz, creates a profile and pairs with Elif.
@MainActor
func pairedSession() async throws -> (SessionModel, InMemoryBackend, RecordingWidgetSync) {
    let (session, backend, widgets) = makeSession()
    await session.signIn(idToken: "t", nonce: "n")
    await session.createProfile(name: "Deniz")
    await PairingModel(session: session).loadInvite()
    await backend.simulatePartnerJoined(elif)
    await session.refresh()
    guard case .paired = session.phase else { throw BackendError.server("pairing failed: \(session.phase)") }
    return (session, backend, widgets)
}

@MainActor
@Suite struct PairingModelTests {
    @Test func joinWithCodeCarriesOverStartDate() async {
        let (session, backend, widgets) = makeSession()
        await session.signIn(idToken: "t", nonce: "n")
        await session.createProfile(name: "Burak")
        let pairing = PairingModel(session: session)
        await pairing.loadInvite()
        await pairing.setRelationshipStart(LocalDate(year: 2023, month: 9, day: 1)!)
        await backend.setAcceptableCode("KZ7QPM", partner: elif)

        pairing.codeInput = "abc"
        #expect(!pairing.canSubmitCode)
        #expect(await pairing.submitCode() == false)
        #expect(pairing.errorKey == "pairing.error.notFound")

        pairing.codeInput = "ABC234"
        #expect(await pairing.submitCode() == false)
        #expect(pairing.errorKey == "pairing.error.notFound")

        pairing.paste("Yakın'da benimle eşleş! Kodum: kz7qpm")
        #expect(pairing.codeInput == "KZ7 QPM")
        #expect(await pairing.submitCode())
        #expect(session.partner == elif)
        #expect(session.couple?.relationshipStart == LocalDate(year: 2023, month: 9, day: 1))
        #expect(widgets.snapshot?.pairing == .paired)
    }

    @Test func waitForPartnerStopsWhenPaired() async {
        let (session, backend, _) = makeSession()
        await session.signIn(idToken: "t", nonce: "n")
        await session.createProfile(name: "Deniz")
        let pairing = PairingModel(session: session)
        await pairing.loadInvite()
        let waiter = Task { await pairing.waitForPartner(every: .milliseconds(10)) }
        try? await Task.sleep(for: .milliseconds(30))
        await backend.simulatePartnerJoined(elif)
        await waiter.value
        #expect(session.partner == elif)
    }

    @Test func liveCounterBeforeSaving() {
        let istanbul = TimeZone(identifier: "Europe/Istanbul")!
        let start = PostgresTimestamp.parse("2025-01-01T12:00:00Z")!
        let now = PostgresTimestamp.parse("2025-01-11T12:00:00Z")!
        #expect(PairingModel.daysTogether(since: start, now: now, timeZone: istanbul) == 10)
    }
}

@MainActor
@Suite struct ComposerModelTests {
    @Test func sendsNoteAndReportsPartnerName() async throws {
        let (session, backend, _) = try await pairedSession()
        let composer = ComposerModel(session: session, imageProcessor: PassthroughImageProcessor())
        composer.mode = .note
        #expect(!composer.canSendNote)
        composer.noteText = "  Seni düşünüyorum  "
        composer.noteStyle = .lilac
        await composer.sendNote()
        #expect(composer.state == .sent(partnerName: "Elif"))
        #expect(composer.sentCount == 1)
        #expect(composer.noteText.isEmpty)
        let post = try #require(await backend.posts.last)
        #expect(post.kind == .note && post.caption == "Seni düşünüyorum" && post.noteStyle == .lilac)
        #expect(post.mediaPath == nil)
    }

    @Test func sendsPhotoWithThumbnailFirstAndCorrectPaths() async throws {
        let (session, backend, _) = try await pairedSession()
        let composer = ComposerModel(session: session, imageProcessor: StubProcessor())
        composer.caption = "kahve ☕️"
        await composer.sendPhoto(Data([1, 2, 3]))
        #expect(composer.state == .sent(partnerName: "Elif"))
        let post = try #require(await backend.posts.last)
        let couple = try #require(session.couple)
        #expect(post.kind == .photo && post.caption == "kahve ☕️")
        #expect(post.thumbPath == StoragePath.thumbnail(coupleID: couple.id, postID: post.id))
        #expect(post.mediaPath == StoragePath.fullImage(coupleID: couple.id, postID: post.id))
        #expect(await backend.storage[post.thumbPath!] == Data("thumb".utf8))
        #expect(await backend.storage[post.mediaPath!] == Data("full".utf8))
        #expect(composer.caption.isEmpty)
    }

    @Test func captionIsClampedTo40Characters() async throws {
        let (session, _, _) = try await pairedSession()
        let composer = ComposerModel(session: session, imageProcessor: PassthroughImageProcessor())
        composer.caption = String(repeating: "a", count: 50)
        #expect(composer.caption.count == 40)
        #expect(composer.captionRemaining == 0)
        composer.noteText = String(repeating: "ş", count: 300)
        #expect(composer.noteRemaining == 0)
    }

    @Test func failuresAndUnpairedState() async throws {
        let (session, backend, _) = try await pairedSession()
        let composer = ComposerModel(session: session, imageProcessor: PassthroughImageProcessor())
        composer.noteText = "selam"
        await backend.setFailNext(URLError(.timedOut))
        await composer.sendNote()
        #expect(composer.state == .failed(errorKey: "composer.error.send"))
        #expect(composer.noteText == "selam", "text is kept for retry")

        let (lonely, _, _) = makeSession()
        let lonelyComposer = ComposerModel(session: lonely, imageProcessor: PassthroughImageProcessor())
        lonelyComposer.noteText = "selam"
        await lonelyComposer.sendNote()
        #expect(lonelyComposer.state == .failed(errorKey: "composer.error.notPaired"))
    }
}

private struct StubProcessor: ImageProcessing {
    func prepare(_ imageData: Data) async throws -> PreparedImage {
        PreparedImage(full: Data("full".utf8), thumbnail: Data("thumb".utf8))
    }
}

@MainActor
@Suite struct MemoriesAndSettingsTests {
    @Test func memoriesLoadSectionsAndSignedThumbnails() async throws {
        let (session, backend, _) = try await pairedSession()
        let composer = ComposerModel(session: session, imageProcessor: StubProcessor())
        await composer.sendPhoto(Data([1]))
        await backend.simulatePartnerPost(kind: .note, caption: "not")
        let memories = MemoriesModel(session: session)
        await memories.reload()
        #expect(memories.posts.count == 2)
        #expect(memories.reachedEnd)
        #expect(memories.thumbnailURLs.count == 1)
        #expect(memories.sections(timeZone: .current).flatMap(\.posts).count == 2)
        let photo = try #require(memories.posts.first { $0.kind == .photo })
        #expect(await memories.fullImageURL(for: photo) != nil)
        let images = try await memories.downloadAllImages { _, _ in }
        #expect(images == [Data("full".utf8)])
    }

    @Test func endCoupleResetsEverything() async throws {
        let (session, backend, widgets) = try await pairedSession()
        let settings = SettingsModel(session: session)
        #expect(await settings.endCouple())
        guard case .pairing(_, nil) = session.phase else { Issue.record("expected pairing"); return }
        #expect(await backend.posts.isEmpty)
        #expect(widgets.snapshot?.pairing == .unpaired)
    }

    @Test func notificationPreviewToggle() async throws {
        let (session, _, _) = try await pairedSession()
        let settings = SettingsModel(session: session)
        #expect(settings.notificationPreview)
        await settings.setNotificationPreview(false)
        #expect(!settings.notificationPreview)
    }

    @Test func deleteAccountSignsOut() async throws {
        let (session, backend, widgets) = try await pairedSession()
        #expect(await SettingsModel(session: session).deleteAccount())
        #expect(session.phase == .signedOut)
        #expect(await backend.deletedAccount)
        #expect(widgets.snapshot == nil)
    }
}

@MainActor
@Suite struct DeviceRegistrarTests {
    @Test func registersOnceAndAgainWhenWidgetTokenAppears() async throws {
        let (_, backend, widgets) = try await pairedSession()
        let registrar = DeviceRegistrar(backend: backend, widgets: widgets)
        await registrar.didReceiveAPNsToken(Data([0xAB, 0xCD]), environment: .sandbox, appVersion: "1.0", locale: "tr")
        await registrar.registerIfNeeded(environment: .sandbox, appVersion: "1.0", locale: "tr")
        #expect(await backend.registeredDevices.count == 1)
        #expect(await backend.registeredDevices.first?.apnsToken == "abcd")

        widgets.pushToken = "ff00"
        await registrar.registerIfNeeded(environment: .sandbox, appVersion: "1.0", locale: "tr")
        #expect(await backend.registeredDevices.count == 2)
        #expect(await backend.registeredDevices.last?.widgetPushToken == "ff00")
    }

    @Test func skipsWhenSignedOut() async {
        let backend = InMemoryBackend()
        let registrar = DeviceRegistrar(backend: backend, widgets: RecordingWidgetSync())
        await registrar.didReceiveAPNsToken(Data([1]), environment: .production, appVersion: nil, locale: nil)
        #expect(await backend.registeredDevices.isEmpty)
    }
}
