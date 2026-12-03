import Foundation

/// State changes driven by practice: recording answers and keeping the exercise queue stocked.
public enum Learner {
    public enum RecordError: Error, Equatable { case readingNotConfirmed }

    /// Record a graded first try: update the skill model and drop the exercise from the queue.
    /// Throws for a grade whose readings the learner has not confirmed yet.
    public static func record(_ exercise: Exercise, grade: Grade, usedHint: Bool, seconds: Double,
                              into state: inout TutorState, now: Date = .now) throws {
        guard !grade.isPending else { throw RecordError.readingNotConfirmed }
        let attempt = Attempt(exercise: exercise, grade: grade, usedHint: usedHint, seconds: seconds, at: now)
        state.attempts.append(attempt)
        state.skillStates[exercise.skillKey] = Mastery.update(
            state.state(exercise.skillKey), score: grade.score, mode: exercise.mode,
            difficulty: exercise.difficulty, usedHint: usedHint, at: now)
        state.queue.removeAll { $0.id == exercise.id }
        // A skill passed only by picking is flagged until it is written out once.
        if exercise.mode == .handwriting {
            state.choiceOnlySkills.remove(exercise.skillKey)
        } else if exercise.isChoiceVersion == true, grade.score >= 0.8,
                  // Written answers carry the grader's line readings; picked ones have none.
                  !state.attempts.contains(where: { $0.skillKey == exercise.skillKey && !$0.grade.lines.isEmpty }) {
            state.choiceOnlySkills.insert(exercise.skillKey)
        }
    }

    /// The exercise to show next, if one is queued for a scheduled skill.
    public static func nextExercise(subject: Subject, state: TutorState, now: Date = .now) -> Exercise? {
        for item in Scheduler.next(subject: subject, state: state, now: now) {
            let candidates = state.queue.filter { $0.skillKey == item.key }
            // Closest difficulty to the current target.
            if let best = candidates.min(by: { abs($0.difficulty - item.difficulty) < abs($1.difficulty - item.difficulty) }) {
                return best
            }
        }
        return nil
    }

    /// Scheduled skills with fewer than `minQueued` usable exercises. Generate for these in the
    /// background so the next exercise is ready the moment the learner finishes one.
    public static func needsExercises(subject: Subject, state: TutorState, now: Date = .now,
                                      minQueued: Int = 2, lookahead: Int = 2) -> [ScheduledSkill] {
        Scheduler.next(subject: subject, state: state, now: now).prefix(lookahead).filter { item in
            state.queue.filter { $0.skillKey == item.key && abs($0.difficulty - item.difficulty) <= 1 }.count < minQueued
        }
    }

    /// Drop queued exercises that no longer fit (difficulty moved on, or skill mastered), and any held back for exams.
    public static func pruneQueue(_ state: inout TutorState) {
        let snapshot = state
        let reserve = Exams.reserved(state.bank)
        state.queue.removeAll { ex in
            if reserve.contains(ex.id) { return true }  // held back for quizzes and exams
            let s = snapshot.state(ex.skillKey)
            return abs(ex.difficulty - s.difficulty) > 1 || snapshot.skills[ex.skillKey] == nil || s.isMastered
        }
    }
}
