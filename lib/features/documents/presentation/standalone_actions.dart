import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../transactions/domain/transaction_status.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../domain/standalone_document.dart';
import 'category_providers.dart';

final attachedStandaloneDocumentsProvider =
    FutureProvider.family<List<StandaloneDocument>, String>(
      (ref, transactionId) => ref
          .watch(standaloneDocumentRepositoryProvider)
          .attachedTo(transactionId),
    );

final standaloneActionsProvider = Provider<StandaloneActions>(
  StandaloneActions.new,
);

class StandaloneActions {
  StandaloneActions(this._ref);

  final Ref _ref;

  String _signedInUid(String action) {
    final uid = _ref.read(currentUserIdProvider);
    if (uid == null) throw StateError('Sign in before $action');
    return uid;
  }

  Future<StandaloneDocument> _existing(String id) async {
    final document = await _ref
        .read(standaloneDocumentRepositoryProvider)
        .get(id);
    if (document == null) throw StateError('No standalone document "$id"');
    return document;
  }

  Future<void> correct(String id, StandaloneDetails details) async {
    if (validateStandaloneClientName(details.clientName) != null ||
        validateStandaloneNote(details.note) != null) {
      throw ArgumentError('Check the client name and note');
    }
    final correctedBy = _signedInUid('correcting a document');
    final before = await _existing(id);
    await _ref
        .read(standaloneDocumentRepositoryProvider)
        .correct(id, details.cleaned(), correctedBy: correctedBy);
    _ref.invalidate(standaloneDocumentProvider(id));
    _ref.invalidate(categoryDocumentsProvider(before.category));
    _ref.invalidate(categoryDocumentsProvider(details.category));
    final transactionId = before.transactionId;
    if (transactionId != null) {
      _ref.invalidate(attachedStandaloneDocumentsProvider(transactionId));
    }
  }

  Future<void> attach(String id, String transactionId) async {
    final attachedBy = _signedInUid('attaching a document');
    final document = await _existing(id);
    if (document.isAttached) {
      throw StateError('This document is already attached to a transaction');
    }
    final transaction = await _ref
        .read(transactionRepositoryProvider)
        .getTransaction(transactionId);
    if (transaction == null) {
      throw StateError('No transaction with id "$transactionId"');
    }
    if (transaction.status == TransactionStatus.cancelled) {
      throw StateError('Cancelled transactions cannot receive documents');
    }
    await _ref
        .read(standaloneDocumentRepositoryProvider)
        .attach(id, transactionId: transactionId, attachedBy: attachedBy);
    _ref.invalidate(standaloneDocumentProvider(id));
    _ref.invalidate(categoryDocumentsProvider(document.category));
    _ref.invalidate(attachedStandaloneDocumentsProvider(transactionId));
  }
}
