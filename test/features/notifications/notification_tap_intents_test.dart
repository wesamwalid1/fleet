import 'package:driver_portal_app/features/notifications/presentation/notification_tap_intents.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts one valid id and ignores null or empty ids', () {
    final intents = NotificationTapIntents();

    intents.submit(null);
    intents.submit('');
    intents.submit('   ');
    expect(intents.pending, isNull);

    intents.submit(' note-1 ');
    expect(intents.pending, 'note-1');
  });

  test('a duplicate of the pending id is not queued again', () {
    final intents = NotificationTapIntents();
    var notices = 0;
    intents.addListener(() => notices += 1);

    intents.submit('note-1');
    intents.submit('note-1');

    expect(intents.pending, 'note-1');
    expect(notices, 1);
  });

  test('the first pending id wins when a different id arrives', () {
    final intents = NotificationTapIntents();

    intents.submit('note-1');
    intents.submit('note-2');

    expect(intents.pending, 'note-1');
  });

  test('consuming clears the pending value', () {
    final intents = NotificationTapIntents();
    intents.submit('note-1');

    final claim = intents.claim();

    expect(claim?.id, 'note-1');
    expect(intents.pending, isNull);
  });

  test('clearing the session drops the pending id', () {
    final intents = NotificationTapIntents();
    intents.submit('note-1');

    intents.clearSession();

    expect(intents.pending, isNull);
    expect(intents.handledId, isNull);
  });

  test('a handled id is not opened again until the session is cleared', () {
    final intents = NotificationTapIntents();
    intents.submit('note-1');
    final claim = intents.claim()!;
    intents.complete(claim.id, claim.generation);

    intents.submit('note-1');
    expect(intents.pending, isNull);

    intents.clearSession();
    intents.submit('note-1');
    expect(intents.pending, 'note-1');
  });

  test('abandoning an attempt lets a later tap retry', () {
    final intents = NotificationTapIntents();
    intents.submit('note-1');
    final claim = intents.claim()!;
    intents.abandon(claim.id, claim.generation);

    intents.submit('note-1');

    expect(intents.pending, 'note-1');
    expect(intents.handledId, isNull);
  });

  test('a tap is ignored while another notification is opening', () {
    final intents = NotificationTapIntents();
    intents.submit('note-1');
    intents.claim();

    intents.submit('note-2');

    expect(intents.pending, isNull);
  });

  test('an old session cannot complete work after logout', () {
    final intents = NotificationTapIntents();
    intents.submit('note-1');
    final claim = intents.claim()!;
    intents.clearSession();

    intents.complete(claim.id, claim.generation);

    expect(intents.handledId, isNull);
    intents.submit('note-1');
    expect(intents.pending, 'note-1');
  });

  testWidgets('the holder survives disposal of a child scope', (tester) async {
    final intents = NotificationTapIntents();
    await tester.pumpWidget(
      RepositoryProvider<NotificationTapIntents>.value(
        value: intents,
        child: const SizedBox(key: Key('scope')),
      ),
    );
    intents.submit('note-1');

    await tester.pumpWidget(const SizedBox());

    expect(intents.pending, 'note-1');
    intents.submit('note-2');
    expect(intents.pending, 'note-1');
  });
}
