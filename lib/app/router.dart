import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets/responsive_scaffold.dart';
import '../features/cases/presentation/cases_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/patients/presentation/patient_form_screen.dart';
import '../features/patients/presentation/patient_profile_screen.dart';
import '../features/patients/presentation/patients_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/templates/presentation/templates_screen.dart';

/// Top-level GoRouter with indexed state preservation across 5 primary sections.
final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  return GoRouter(
    initialLocation: '/dashboard',
    routes: <RouteBase>[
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
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
