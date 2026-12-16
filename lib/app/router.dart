import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/app_user.dart';
import '../features/auth/presentation/auth_providers.dart';
import '../features/auth/presentation/screens/loading_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/documents/presentation/screens/attach_transaction_screen.dart';
import '../features/documents/presentation/screens/category_documents_screen.dart';
import '../features/documents/presentation/screens/document_viewer_screen.dart';
import '../features/documents/presentation/screens/standalone_document_screen.dart';
import '../features/transactions/domain/document_category.dart';
import '../features/price_records/presentation/screens/price_record_form_screen.dart';
import '../features/price_records/presentation/screens/price_record_list_screen.dart';
import '../features/price_records/presentation/screens/price_record_loader_screens.dart';
import '../features/transactions/presentation/screens/edit_transaction_screen.dart';
import '../features/transactions/presentation/screens/home_screen.dart';
import '../features/transactions/presentation/screens/transaction_detail_screen.dart';
import '../features/transactions/presentation/screens/transaction_form_screen.dart';
import 'routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ValueNotifier<AsyncValue<AppUser?>>(const AsyncLoading());
  ref.listen<AsyncValue<AppUser?>>(
    authStateProvider,
    (previous, next) => authState.value = next,
    fireImmediately: true,
  );

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: authState,
    redirect: (context, state) =>
        authRedirect(authState.value, state.matchedLocation),
    routes: [
      GoRoute(
        path: AppRoutes.loading,
        builder: (context, state) => const LoadingScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeScreen(title: 'Home'),
      ),
      GoRoute(
        path: AppRoutes.newTransaction,
        builder: (context, state) => const TransactionFormScreen(),
      ),
      GoRoute(
        path: AppRoutes.transactionPattern,
        builder: (context, state) =>
            TransactionDetailScreen(transactionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.editTransactionPattern,
        builder: (context, state) =>
            EditTransactionScreen(transactionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.documentViewerPattern,
        builder: (context, state) => DocumentViewerScreen(
          transactionId: state.pathParameters['id']!,
          documentId: state.pathParameters['documentId']!,
        ),
      ),
      GoRoute(
        path: AppRoutes.officePriceRecordPattern,
        builder: (context, state) =>
            OfficePriceRecordScreen(transactionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.priceRecords,
        builder: (context, state) => const PriceRecordListScreen(),
      ),
      GoRoute(
        path: AppRoutes.newPriceRecord,
        builder: (context, state) => const PriceRecordFormScreen(),
      ),
      GoRoute(
        path: AppRoutes.editPriceRecordPattern,
        builder: (context, state) =>
            EditPriceRecordScreen(recordId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.categoryDocumentsPattern,
        builder: (context, state) {
          final key = state.pathParameters['key'];
          final category = DocumentCategory.values
              .where((category) => category.key == key)
              .firstOrNull;
          if (category == null) {
            return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Category not found')),
            );
          }
          return CategoryDocumentsScreen(category: category);
        },
      ),
      GoRoute(
        path: AppRoutes.attachStandalonePattern,
        builder: (context, state) => const AttachTransactionScreen(),
      ),
      GoRoute(
        path: AppRoutes.standaloneImagePattern,
        builder: (context, state) => StandaloneImageViewerScreen(
          documentId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: AppRoutes.standaloneDocumentPattern,
        builder: (context, state) =>
            StandaloneDocumentScreen(documentId: state.pathParameters['id']!),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    authState.dispose();
  });
  return router;
});

String? authRedirect(AsyncValue<AppUser?> authState, String location) {
  final stillChecking = authState.isLoading && !authState.hasValue;
  if (stillChecking) {
    return location == AppRoutes.loading ? null : AppRoutes.loading;
  }

  final signedIn = authState.value != null;
  if (!signedIn) {
    return location == AppRoutes.login ? null : AppRoutes.login;
  }

  final onAuthScreen =
      location == AppRoutes.login || location == AppRoutes.loading;
  return onAuthScreen ? AppRoutes.home : null;
}
