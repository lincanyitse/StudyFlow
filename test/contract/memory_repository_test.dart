import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';

import 'study_repository_contract.dart';

void main() {
  runStudyRepositoryContract('memory', () async => MemoryStudyRepository());
}
