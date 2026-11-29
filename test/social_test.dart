import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miragemobile/closet/closet_module.dart';
import 'package:miragemobile/closet/domain/closet_repository.dart';
import 'package:miragemobile/closet/domain/outfit.dart';
import 'package:miragemobile/shared/theme/mirage_theme.dart';
import 'package:miragemobile/social/community_screen.dart';
import 'package:miragemobile/social/copy_look.dart';
import 'package:miragemobile/social/latest_posts.dart';

import 'closet_fakes.dart';
import 'support/fake_social_repository.dart';

ClosetModule _module(FakeCloset closet) => ClosetModule(
  accessToken: () async => 'token',
  closetRepository: closet,
);

void main() {
  testWidgets('shows the feed, likes a look and comments on it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final social = FakeSocialRepository()..items = [fakePost()];
    final module = _module(FakeCloset());
    addTearDown(module.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: mirageTheme(),
        home: CommunityScreen(
          social: social,
          closet: module,
          navigation: const SizedBox(),
          onHome: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lavender days'), findsOneWidget);

    await tester.ensureVisible(find.text('Like'));
    await tester.tap(find.text('Like'));
    await tester.pumpAndSettle();
    expect(social.log, contains('like p1 true'));
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.ensureVisible(find.text('Comment'));
    await tester.tap(find.text('Comment'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('comment-field')),
      'Love it',
    );
    await tester.tap(find.byTooltip('Send comment'));
    await tester.pumpAndSettle();
    expect(social.log, contains('comment p1 Love it'));
    expect(find.text('Love it'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home shows the latest posts and opens Community', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: mirageTheme(),
        home: Scaffold(
          body: LatestPosts(
            social: FakeSocialRepository()..items = [fakePost()],
            onOpen: () => opened = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mia Chen'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('latest-p1')));
    expect(opened, isTrue);
  });

  test('copying a look creates reference pieces and an outfit', () async {
    final closet = FakeCloset();
    final outfits = FakeOutfits();
    final module = ClosetModule(
      accessToken: () async => 'token',
      closetRepository: closet,
      outfitRepository: outfits,
    );
    addTearDown(module.dispose);
    final social = FakeSocialRepository()
      ..bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0]);

    expect(await copyLook(module, social, fakePost()), 1);
    expect(closet.created?.description, 'Reference from @mia');
    expect(outfits.created.single, [module.closet.garments.single.id]);
  });

  test('a failed copy leaves no pieces behind', () async {
    final closet = FakeCloset();
    final module = ClosetModule(
      accessToken: () async => 'token',
      closetRepository: closet,
      outfitRepository: FakeOutfits()..fail = true,
    );
    addTearDown(module.dispose);
    final social = FakeSocialRepository()
      ..bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0]);

    await expectLater(
      copyLook(module, social, fakePost()),
      throwsA(isA<Exception>()),
    );
    expect(module.closet.garments, isEmpty);
  });
}

/// Only what copying a look needs.
class FakeOutfits implements OutfitRepository {
  final created = <List<String>>[];
  bool fail = false;

  @override
  Future<SavedOutfit> create(OutfitDetails details, List<String> ids) async {
    if (fail) throw const ClosetException('SERVICE_UNAVAILABLE');
    created.add(ids);
    return SavedOutfit(
      id: 'o1',
      garmentIds: ids,
      hasImage: false,
      complete: true,
    );
  }

  @override
  void close() {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
