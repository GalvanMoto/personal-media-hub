import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/core/router/app_routes.dart';
import 'package:personal_media_hub/shared/widgets/app_bottom_navigation.dart';

import 'support/test_app.dart';

/// A layout that does not fit throws in tests, so visiting each page is the check.
void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());
  tearDown(() => closeDatabase(db));

  const sizes = {
    'small phone': Size(360, 640),
    'OPPO portrait': Size(411, 904),
    'OPPO landscape': Size(904, 411),
    'tablet portrait': Size(800, 1280),
    'tablet landscape': Size(1280, 800),
  };
  const routes = [
    AppRoutes.home,
    AppRoutes.videos,
    AppRoutes.audio,
    AppRoutes.photos,
    AppRoutes.browse,
    AppRoutes.search,
    AppRoutes.settings,
    AppRoutes.settingsPermissions,
    AppRoutes.settingsColorOs,
    AppRoutes.settingsLibrary,
    AppRoutes.settingsCloud,
    AppRoutes.settingsDuplicates,
    AppRoutes.settingsDiagnostics,
    AppRoutes.settingsAbout,
  ];

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    for (final scale in [0.9, 1.0, 1.3]) {
      testWidgets('every page fits on a $name at ${scale}x text', (tester) async {
        await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
        await pumpApp(
          tester,
          db: db,
          platform: TestPlatform(permissions: mediaPermissions(PermissionStatusDto.granted)),
          size: size,
          textScale: scale,
        );
        expect(
          find.byType(AppSideNavigation),
          size.width >= 720 ? findsOneWidget : findsNothing,
        );
        final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
        for (final route in routes) {
          router.go(route);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: route);
          final page = find.byType(CustomScrollView).hitTestable();
          if (page.evaluate().isNotEmpty) {
            await tester.drag(page.first, const Offset(0, -500), warnIfMissed: false);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '$route, scrolled');
          }
        }
      });
    }
  }

  testWidgets('pages without access fit on the smallest screen', (tester) async {
    await pumpApp(
      tester,
      db: db,
      platform: TestPlatform(),
      size: const Size(360, 640),
      textScale: 1.3,
    );
    for (final tab in ['Videos', 'Music', 'Photos', 'Browse', 'Home']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}
