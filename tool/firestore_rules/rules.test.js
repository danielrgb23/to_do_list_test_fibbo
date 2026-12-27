import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, setDoc } from 'firebase/firestore';

let environment;

before(async () => {
  environment = await initializeTestEnvironment({
    projectId: 'demo-tarefas',
    firestore: {
      rules: readFileSync(
        new URL('../../firestore.rules', import.meta.url),
        'utf8',
      ),
    },
  });
});

beforeEach(async () => {
  await environment.clearFirestore();
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'users/ana'), { name: 'Ana' });
    await setDoc(doc(context.firestore(), 'users/ana/tasks/1'), { title: 'A' });
  });
});

after(() => environment.cleanup());

test('a dona lê e grava as próprias tarefas', async () => {
  const db = environment.authenticatedContext('ana').firestore();
  await assertSucceeds(getDoc(doc(db, 'users/ana')));
  await assertSucceeds(getDocs(collection(db, 'users/ana/tasks')));
  await assertSucceeds(setDoc(doc(db, 'users/ana/tasks/2'), { title: 'B' }));
});

test('outra conta não lê nem grava', async () => {
  const db = environment.authenticatedContext('bia').firestore();
  await assertFails(getDoc(doc(db, 'users/ana')));
  await assertFails(getDocs(collection(db, 'users/ana/tasks')));
  await assertFails(setDoc(doc(db, 'users/ana/tasks/1'), { title: 'X' }));
});

test('sem login, nada é acessível', async () => {
  const db = environment.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(db, 'users/ana/tasks/1')));
  await assertFails(setDoc(doc(db, 'users/ana/tasks/1'), { title: 'X' }));
});

test('caminhos fora de users/{uid} são negados', async () => {
  const db = environment.authenticatedContext('ana').firestore();
  await assertFails(getDoc(doc(db, 'config/geral')));
  await assertFails(setDoc(doc(db, 'tasks/1'), { title: 'X' }));
});
