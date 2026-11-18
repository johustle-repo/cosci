import { after, before, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc } from 'firebase/firestore';

let environment;

before(async () => {
  environment = await initializeTestEnvironment({
    projectId: 'psueducode-apk',
    firestore: { rules: readFileSync('firestore.rules', 'utf8') },
  });
});

beforeEach(async () => {
  await environment.clearFirestore();
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'users/student-1'), {
      uid: 'student-1', email: 'student@psu.edu.ph', role: 'student', accountStatus: 'active',
      program: 'BS Computer Science', yearLevel: '1st Year',
    });
    await setDoc(doc(context.firestore(), 'users/instructor-1'), {
      uid: 'instructor-1', email: 'instructor@psu.edu.ph', role: 'instructor', accountStatus: 'active',
    });
    await setDoc(doc(context.firestore(), 'users/student-1/simulation_attempts/attempt-1'), {
      title: 'Loops', sourceCode: 'code', result: 'possibleLogicError',
    });
  });
});

after(async () => environment.cleanup());

test('student cannot read another learner attempt', async () => {
  const db = () => environment.authenticatedContext('student-2', { email: 'other@psu.edu.ph' }).firestore();
  await assertFails(getDoc(doc(db(), 'users/student-1/simulation_attempts/attempt-1')));
});

test('instructor can read attempts and update feedback only', async () => {
  const db = environment.authenticatedContext('instructor-1', { email: 'instructor@psu.edu.ph' }).firestore();
  const attempt = doc(db, 'users/student-1/simulation_attempts/attempt-1');
  await assertSucceeds(getDoc(attempt));
  await assertSucceeds(updateDoc(attempt, {
    instructorFeedback: 'Review the loop condition.', reviewedBy: 'instructor-1', reviewedAt: new Date(),
  }));
  await assertFails(updateDoc(attempt, { sourceCode: 'tampered' }));
});

test('student can create an attempt in their own account', async () => {
  const db = environment.authenticatedContext('student-1', { email: 'student@psu.edu.ph' }).firestore();
  await assertSucceeds(setDoc(doc(db, 'users/student-1/simulation_attempts/new-attempt'), {
    title: 'Variables', result: 'passed',
  }));
  assert.ok(true);
});

async function seedLesson(data) {
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'lessons/lesson-1'), {
      title: 'Loops', isPublished: false, sortOrder: 1, ...data,
    });
  });
}

const decision = (status, note = '') => ({
  reviewStatus: status, reviewNote: note, reviewedBy: 'Instructor (instructor@psu.edu.ph)',
  reviewedByUid: 'instructor-1', reviewedAt: new Date(), updatedAt: new Date(),
});

test('instructor can approve a lesson that is pending review', async () => {
  await seedLesson({ reviewStatus: 'pending_review' });
  const db = environment.authenticatedContext('instructor-1', { email: 'instructor@psu.edu.ph' }).firestore();
  await assertSucceeds(updateDoc(doc(db, 'lessons/lesson-1'), decision('approved')));
});

test('instructor must leave notes when requesting changes', async () => {
  await seedLesson({ reviewStatus: 'pending_review' });
  const db = environment.authenticatedContext('instructor-1', { email: 'instructor@psu.edu.ph' }).firestore();
  await assertFails(updateDoc(doc(db, 'lessons/lesson-1'), decision('changes_requested', '')));
  await assertSucceeds(updateDoc(doc(db, 'lessons/lesson-1'), decision('changes_requested', 'Fix the output.')));
});

test('instructor cannot publish, edit content, or review a lesson not submitted', async () => {
  await seedLesson({ reviewStatus: 'pending_review' });
  const db = environment.authenticatedContext('instructor-1', { email: 'instructor@psu.edu.ph' }).firestore();
  const lesson = doc(db, 'lessons/lesson-1');
  await assertFails(updateDoc(lesson, { ...decision('approved'), isPublished: true }));
  await assertFails(updateDoc(lesson, { ...decision('approved'), title: 'Changed' }));
  await seedLesson({ reviewStatus: 'draft' });
  await assertFails(updateDoc(lesson, decision('approved')));
});

test('student cannot approve a lesson', async () => {
  await seedLesson({ reviewStatus: 'pending_review' });
  const db = environment.authenticatedContext('student-1', { email: 'student@psu.edu.ph' }).firestore();
  await assertFails(updateDoc(doc(db, 'lessons/lesson-1'), {
    ...decision('approved'), reviewedByUid: 'student-1',
  }));
});

async function seedQuiz(data) {
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'quizzes/quiz-1'), {
      title: 'Loops quiz', isPublished: false, ...data,
    });
    await setDoc(doc(context.firestore(), 'quiz_answer_keys/quiz-1/questions/q1'), {
      correctAnswer: '3',
    });
  });
}

test('instructor can approve a pending quiz but not publish it', async () => {
  await seedQuiz({ reviewStatus: 'pending_review' });
  const db = environment.authenticatedContext('instructor-1', { email: 'instructor@psu.edu.ph' }).firestore();
  const quiz = doc(db, 'quizzes/quiz-1');
  await assertFails(updateDoc(quiz, { ...decision('approved'), isPublished: true }));
  await assertSucceeds(updateDoc(quiz, decision('approved')));
});

test('instructor cannot review a quiz that was not submitted', async () => {
  await seedQuiz({ reviewStatus: 'draft' });
  const db = environment.authenticatedContext('instructor-1', { email: 'instructor@psu.edu.ph' }).firestore();
  await assertFails(updateDoc(doc(db, 'quizzes/quiz-1'), decision('approved')));
});

test('instructor can read quiz answer keys; students cannot', async () => {
  await seedQuiz({ reviewStatus: 'pending_review' });
  const instructor = environment.authenticatedContext('instructor-1', { email: 'instructor@psu.edu.ph' }).firestore();
  const student = environment.authenticatedContext('student-1', { email: 'student@psu.edu.ph' }).firestore();
  await assertSucceeds(getDoc(doc(instructor, 'quiz_answer_keys/quiz-1/questions/q1')));
  await assertFails(getDoc(doc(student, 'quiz_answer_keys/quiz-1/questions/q1')));
  await assertFails(setDoc(doc(instructor, 'quiz_answer_keys/quiz-1/questions/q1'), { correctAnswer: 'x' }));
});
