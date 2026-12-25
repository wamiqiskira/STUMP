import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/app_providers.dart';
import '../core/widgets/responsive_scaffold.dart';
import '../features/ai_assistant/presentation/ai_interview_screen.dart';
import '../features/anatomy/presentation/anatomy_studio_screen.dart';
import '../features/authentication/presentation/auth_providers.dart';
import '../features/authentication/presentation/auth_screen.dart';
import '../features/authentication/presentation/welcome_auth_screen.dart';
import '../features/cases/presentation/case_detail_screen.dart';
import '../features/cases/presentation/case_form_screen.dart';
import '../features/cases/presentation/cases_screen.dart';
import '../features/cases/presentation/clinical_record_sheet_screen.dart';
import '../features/cases/presentation/device_library_screen.dart';
import '../features/clinical_assessment/presentation/clinical_workspace_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/fabrication/presentation/fabrication_workspace_screen.dart';
import '../features/measurements/presentation/measurement_session_screen.dart';
import '../features/patients/presentation/patient_form_screen.dart';
import '../features/patients/presentation/patient_profile_screen.dart';
import '../features/patients/presentation/patients_screen.dart';
import '../features/photography/presentation/photo_annotation_screen.dart';
import '../features/photography/presentation/photo_gallery_screen.dart';
import '../features/reports/presentation/reports_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/settings/presentation/sync_center_screen.dart';
import '../features/templates/presentation/template_builder_screen.dart';
import '../features/templates/presentation/templates_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Top-level GoRouter with indexed state preservation across 5 primary sections
/// and a first-open `/welcome` Google OAuth gate in cloud-configured builds.
final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final _RouterRefreshNotifier refreshNotifier = _RouterRefreshNotifier();
  ref.listen<AsyncValue<Object?>>(
    authSessionProvider,
    (_, __) => refreshNotifier.refresh(),
  );
  ref.listen<AsyncValue<bool>>(
    offlineGuestModeProvider,
    (_, __) => refreshNotifier.refresh(),
  );
  ref.onDispose(refreshNotifier.dispose);

  final router = GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refreshNotifier,
    redirect: (BuildContext context, GoRouterState state) {
      final env = ref.read(environmentConfigProvider);
      if (!env.hasCloudBackend) return null;

      final bool isWelcome = state.matchedLocation == '/welcome';
      final authAsync = ref.read(authSessionProvider);
      final guestAsync = ref.read(offlineGuestModeProvider);

      if (authAsync.isLoading || guestAsync.isLoading) {
        return isWelcome ? null : '/welcome';
      }

      final bool hasAccess =
          authAsync.valueOrNull != null || (guestAsync.valueOrNull ?? false);
      if (!hasAccess && !isWelcome) return '/welcome';
      if (hasAccess && isWelcome) return '/dashboard';
      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/welcome',
        name: 'welcome',
        builder:
            (BuildContext context, GoRouterState state) =>
                const WelcomeAuthScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (
          BuildContext context,
          GoRouterState state,
          StatefulNavigationShell navigationShell,
        ) {
          return ResponsiveScaffold(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/dashboard',
                name: 'dashboard',
                builder:
                    (BuildContext context, GoRouterState state) =>
                        const DashboardScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'records/new',
                    name: 'record_new',
                    builder:
                        (BuildContext context, GoRouterState state) =>
                            const ClinicalRecordSheetScreen(),
                  ),
                  GoRoute(
                    path: 'records/:caseId',
                    name: 'record_open',
                    builder: (BuildContext context, GoRouterState state) {
                      final String caseId = state.pathParameters['caseId']!;
                      return ClinicalRecordSheetScreen(caseId: caseId);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/patients',
                name: 'patients',
                builder:
                    (BuildContext context, GoRouterState state) =>
                        const PatientsScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'new',
                    name: 'patient_new',
                    builder:
                        (BuildContext context, GoRouterState state) =>
                            const PatientFormScreen(),
                  ),
                  GoRoute(
                    path: ':patientId',
                    name: 'patient_profile',
                    builder: (BuildContext context, GoRouterState state) {
                      final String patientId =
                          state.pathParameters['patientId']!;
                      return PatientProfileScreen(patientId: patientId);
                    },
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'edit',
                        name: 'patient_edit',
                        builder: (BuildContext context, GoRouterState state) {
                          final String patientId =
                              state.pathParameters['patientId']!;
                          return PatientFormScreen(patientId: patientId);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/cases',
                name: 'cases',
                builder:
                    (BuildContext context, GoRouterState state) =>
                        const CasesScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'new',
                    name: 'case_new',
                    builder: (BuildContext context, GoRouterState state) {
                      final String? patientId =
                          state.uri.queryParameters['patientId'];
                      return CaseFormScreen(initialPatientId: patientId);
                    },
                  ),
                  GoRoute(
                    path: 'devices',
                    name: 'device_library',
                    builder:
                        (BuildContext context, GoRouterState state) =>
                            const DeviceLibraryScreen(),
                  ),
                  GoRoute(
                    path: ':caseId',
                    name: 'case_detail',
                    builder: (BuildContext context, GoRouterState state) {
                      final String caseId = state.pathParameters['caseId']!;
                      return CaseDetailScreen(caseId: caseId);
                    },
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'edit',
                        name: 'case_edit',
                        builder: (BuildContext context, GoRouterState state) {
                          final String caseId = state.pathParameters['caseId']!;
                          return CaseFormScreen(caseId: caseId);
                        },
                      ),
                      GoRoute(
                        path: 'measurements',
                        name: 'case_measurements',
                        builder: (BuildContext context, GoRouterState state) {
                          final String caseId = state.pathParameters['caseId']!;
                          return MeasurementSessionScreen(caseId: caseId);
                        },
                      ),
                      GoRoute(
                        path: 'reports',
                        name: 'case_reports',
                        builder: (BuildContext context, GoRouterState state) {
                          final String caseId = state.pathParameters['caseId']!;
                          return ReportsScreen(caseId: caseId);
                        },
                      ),
                      GoRoute(
                        path: 'fabrication',
                        name: 'case_fabrication',
                        builder: (BuildContext context, GoRouterState state) {
                          final String caseId = state.pathParameters['caseId']!;
                          return FabricationWorkspaceScreen(caseId: caseId);
                        },
                      ),
                      GoRoute(
                        path: 'clinical',
                        name: 'case_clinical',
                        builder: (BuildContext context, GoRouterState state) {
                          final String caseId = state.pathParameters['caseId']!;
                          return ClinicalWorkspaceScreen(caseId: caseId);
                        },
                      ),
                      GoRoute(
                        path: 'ai-interview',
                        name: 'case_ai_interview',
                        builder: (BuildContext context, GoRouterState state) {
                          final String caseId = state.pathParameters['caseId']!;
                          return AiInterviewScreen(caseId: caseId);
                        },
                      ),
                      GoRoute(
                        path: 'anatomy',
                        name: 'case_anatomy',
                        builder: (BuildContext context, GoRouterState state) {
                          final String caseId = state.pathParameters['caseId']!;
                          final String? landmark =
                              state.uri.queryParameters['landmark'];
                          final String? model =
                              state.uri.queryParameters['model'];
                          return AnatomyStudioScreen(
                            caseId: caseId,
                            highlightLandmarkCode: landmark,
                            initialModelId: model,
                          );
                        },
                      ),
                      GoRoute(
                        path: 'photos',
                        name: 'case_photos',
                        builder: (BuildContext context, GoRouterState state) {
                          final String caseId = state.pathParameters['caseId']!;
                          return PhotoGalleryScreen(caseId: caseId);
                        },
                        routes: <RouteBase>[
                          GoRoute(
                            path: ':photoId/annotate',
                            name: 'photo_annotate',
                            builder: (
                              BuildContext context,
                              GoRouterState state,
                            ) {
                              final String caseId =
                                  state.pathParameters['caseId']!;
                              final String photoId =
                                  state.pathParameters['photoId']!;
                              return PhotoAnnotationScreen(
                                caseId: caseId,
                                photoId: photoId,
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/templates',
                name: 'templates',
                builder:
                    (BuildContext context, GoRouterState state) =>
                        const TemplatesScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'new',
                    name: 'template_new',
                    builder:
                        (BuildContext context, GoRouterState state) =>
                            const TemplateBuilderScreen(),
                  ),
                  GoRoute(
                    path: ':templateId',
                    name: 'template_edit',
                    builder: (BuildContext context, GoRouterState state) {
                      final String templateId =
                          state.pathParameters['templateId']!;
                      return TemplateBuilderScreen(templateId: templateId);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/settings',
                name: 'settings',
                builder:
                    (BuildContext context, GoRouterState state) =>
                        const SettingsScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'account',
                    name: 'settings_account',
                    builder:
                        (BuildContext context, GoRouterState state) =>
                            const AuthScreen(),
                  ),
                  GoRoute(
                    path: 'sync',
                    name: 'settings_sync',
                    builder:
                        (BuildContext context, GoRouterState state) =>
                            const SyncCenterScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
