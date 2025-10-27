import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/tasks_repository_impl.dart';
import '../../domain/usecases/create_task.dart';
import '../../domain/usecases/get_task_details.dart';
import '../../domain/usecases/get_all_tasks.dart';
import '../../domain/usecases/delete_task.dart'; // Import DeleteTask
import '../../domain/usecases/edit_task.dart';   // Import EditTask
import '../../data/datasources/tasks_local_datasource.dart'; // Import local data source
import '../../domain/repositories/tasks_repository.dart';
import '../../domain/entities/task.dart';

final tasksLocalDataSourceProvider = Provider((ref) => TasksLocalDataSource()); // Provide local data source
final tasksRepositoryProvider = Provider<TasksRepository>((ref) => TasksRepositoryImpl(ref.watch(tasksLocalDataSourceProvider))); // Use local data source

final createTaskUseCaseProvider = Provider((ref) => CreateTask(ref.watch(tasksRepositoryProvider)));
final getTaskDetailsUseCaseProvider = Provider((ref) => GetTaskDetails(ref.watch(tasksRepositoryProvider)));
final getAllTasksUseCaseProvider = Provider((ref) => GetAllTasks(ref.watch(tasksRepositoryProvider))); // Provide the new use case
final deleteTaskUseCaseProvider = Provider((ref) => DeleteTask(ref.watch(tasksRepositoryProvider))); // Provide DeleteTask use case
final editTaskUseCaseProvider = Provider((ref) => EditTask(ref.watch(tasksRepositoryProvider)));     // Provide EditTask use case

final searchQueryProvider = StateProvider<String>((ref) => '');

final filteredTasksProvider = Provider<AsyncValue<List<Task>>>((ref) {
  final searchQuery = ref.watch(searchQueryProvider);
  final tasksAsyncValue = ref.watch(tasksProvider);

  return tasksAsyncValue.when(
    data: (tasks) {
      if (searchQuery.isEmpty) {
        return AsyncValue.data(tasks);
      }
      final filteredTasks = tasks.where((task) {
        return task.title.toLowerCase().contains(searchQuery.toLowerCase());
      }).toList();
      return AsyncValue.data(filteredTasks);
    },
    loading: () => const AsyncValue.loading(),
    error: (error, stack) => AsyncValue.error(error, stack),
  );
});

final tasksProvider = StateNotifierProvider<TasksNotifier, AsyncValue<List<Task>>>((ref) {
  return TasksNotifier(
    ref.watch(createTaskUseCaseProvider),
    ref.watch(getAllTasksUseCaseProvider),
    ref.watch(deleteTaskUseCaseProvider),
    ref.watch(editTaskUseCaseProvider),
  );
});

class TasksNotifier extends StateNotifier<AsyncValue<List<Task>>> {
  final CreateTask _createTask;
  final GetAllTasks _getAllTasks;
  final DeleteTask _deleteTask;
  final EditTask _editTask;

  TasksNotifier(
    this._createTask,
    this._getAllTasks,
    this._deleteTask,
    this._editTask,
  ) : super(const AsyncValue.loading()) {
    getAllTasks(); // Fetch tasks when the notifier is initialized
  }

  Future<void> getAllTasks() async {
    state = const AsyncValue.loading();
    try {
      final tasks = await _getAllTasks();
      state = AsyncValue.data(tasks);
    } catch (e, s) {
      state = AsyncValue.error(e, s);
    }
  }

  Future<void> createTask(String title, String description) async {
    try {
      final newTask = await _createTask(title, description);
      if (state.hasValue && state.value != null) {
        state = AsyncValue.data([newTask, ...state.value!]);
      } else {
        await getAllTasks();
      }
    } catch (e, s) {
      state = AsyncValue.error(e, s);
      rethrow;
    }
  }

  Future<void> deleteTask(int taskId) async {
    if (!state.hasValue) return;
    try {
      await _deleteTask(taskId);
      state = AsyncValue.data(state.value!.where((task) => task.id != taskId).toList());
    } catch (e, s) {
      state = AsyncValue.error(e, s);
      rethrow;
    }
  }

  Future<void> editTask(Task updatedTask) async {
    if (!state.hasValue) return;
    try {
      final editedTask = await _editTask(updatedTask);
      state = AsyncValue.data(
        state.value!.map((task) => task.id == editedTask.id ? editedTask : task).toList(),
      );
    } catch (e, s) {
      state = AsyncValue.error(e, s);
      rethrow;
    }
  }
}
