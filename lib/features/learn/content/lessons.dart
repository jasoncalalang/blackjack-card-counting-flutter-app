import 'package:ace_count/core/tutorial/lesson_model.dart';

List<Lesson> get lessons => const []; // STUB(tutorial-content) // 13, in order
Lesson? lessonById(String id) {
  for (final lesson in lessons) {
    if (lesson.id == id) return lesson;
  }
  return null;
}
