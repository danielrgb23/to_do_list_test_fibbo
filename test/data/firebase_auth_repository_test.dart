import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:to_do_list/data/firebase_auth_repository.dart';
import 'package:to_do_list/domain/auth_repository.dart';

void main() {
  final ana = MockUser(
    uid: 'ana',
    displayName: 'Ana',
    email: 'ana@example.com',
  );

  Matcher failsWith(AuthFailure failure) => throwsA(
    isA<AuthException>().having((e) => e.failure, 'failure', failure),
  );

  test('entra, informa o usuário e sai', () async {
    final repository = FirebaseAuthRepository(MockFirebaseAuth(mockUser: ana));
    expect(repository.currentUser, isNull);

    final user = await repository.signIn(
      email: 'ana@example.com',
      password: 'qualquer',
    );
    expect(user.uid, 'ana');
    expect(repository.currentUser?.name, 'Ana');

    await repository.signOut();
    expect(repository.currentUser, isNull);
  });

  test('o cadastro já devolve o nome informado', () async {
    final repository = FirebaseAuthRepository(MockFirebaseAuth());

    final user = await repository.signUp(
      name: 'Bia',
      email: 'bia@example.com',
      password: 'segredo',
    );

    expect(user.name, 'Bia');
    expect(user.email, 'bia@example.com');
  });

  for (final (code, failure) in [
    ('invalid-credential', AuthFailure.invalidCredentials),
    ('user-not-found', AuthFailure.invalidCredentials),
    ('wrong-password', AuthFailure.invalidCredentials),
    ('network-request-failed', AuthFailure.network),
    ('codigo-novo', AuthFailure.unknown),
  ]) {
    test('traduz o erro de login "$code"', () {
      final auth = MockFirebaseAuth(mockUser: ana);
      whenCalling(
        Invocation.method(#signInWithEmailAndPassword, null),
      ).on(auth).thenThrow(FirebaseAuthException(code: code));

      expect(
        FirebaseAuthRepository(
          auth,
        ).signIn(email: 'ana@example.com', password: 'x'),
        failsWith(failure),
      );
    });
  }

  test('sem Firebase, o login falha com uma explicação', () {
    const repository = UnavailableAuthRepository();

    expect(repository.isAvailable, isFalse);
    expect(repository.currentUser, isNull);
    expect(
      repository.signIn(email: 'a@b.c', password: 'x'),
      failsWith(AuthFailure.unavailable),
    );
  });
}
