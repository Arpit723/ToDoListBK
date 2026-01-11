import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'models/task.dart';
import 'services/notification_service.dart';
import 'services/firestore_service.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/task_detail_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  // Note: This will fail until you add google-services.json (Android) and GoogleService-Info.plist (iOS)
  try {
    await Firebase.initializeApp();
  } catch (e) {
    // If Firebase is not configured, show an error
    debugPrint('Firebase initialization error: $e');
  }

  // Initialize notification service
  await NotificationService.initialize();

  runApp(const TodoApp());
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Todo List',
      theme: ThemeData(
        primarySwatch: Colors.red,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF8B0000),
          primary: const Color(0xFF8B0000),
          onPrimary: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF8B0000),
          elevation: 2,
          shadowColor: Colors.grey,
        ),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(color: Color(0xFF8B0000), fontWeight: FontWeight.bold),
          headlineMedium: TextStyle(color: Color(0xFF8B0000), fontWeight: FontWeight.bold),
          headlineSmall: TextStyle(color: Color(0xFF8B0000), fontWeight: FontWeight.bold),
          titleLarge: TextStyle(color: Color(0xFF8B0000), fontWeight: FontWeight.bold),
          titleMedium: TextStyle(color: Color(0xFF8B0000), fontWeight: FontWeight.bold),
          titleSmall: TextStyle(color: Color(0xFF8B0000), fontWeight: FontWeight.bold),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF8B0000),
          foregroundColor: Colors.white,
        ),
      ),
      home: const AppWrapper(),
    );
  }
}

class AppWrapper extends StatelessWidget {
  const AppWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return SplashScreen(
      loginScreen: const LoginScreen(),
      homeScreen: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasData) {
          return const TodoListScreen();
        }

        return const LoginScreen();
      },
    );
  }
}

class TodoListScreen extends StatefulWidget {
  const TodoListScreen({super.key});

  @override
  State<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends State<TodoListScreen> {
  final _firestoreService = FirestoreService();
  List<Task> _tasks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    try {
      final tasks = await _firestoreService.getUserTasks(userId);
      if (mounted) {
        setState(() {
          _tasks = tasks;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading tasks: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // TaskDetailScreen callbacks - need to match expected signatures
  void _onEditTask(String taskId, String newTitle) {
    // Find the task and update it with new data from Firestore
    // We'll reload tasks after returning from detail screen
  }

  void _onDeleteTask(String taskId) async {
    try {
      final taskToDelete = _tasks.firstWhere((task) => task.id == taskId);
      NotificationService.cancelTaskNotifications(taskToDelete);
      await _firestoreService.deleteTask(taskId);
      _loadTasks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting task: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _onToggleCompletion(String taskId) async {
    try {
      final task = _tasks.firstWhere((t) => t.id == taskId);
      await _firestoreService.toggleTaskStatus(taskId, task.status);
      _loadTasks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating task: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _navigateToNewTask() {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    final newTask = Task(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      title: '',
      description: '',
      createdAt: DateTime.now(),
      dueDate: null,
      category: TaskCategory.transportation,
      status: TaskStatus.assigned,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TaskDetailScreen(
          task: newTask,
          onEditTask: _onEditTask,
          onDeleteTask: _onDeleteTask,
          onToggleCompletion: _onToggleCompletion,
          isNewTask: true,
        ),
      ),
    ).then((_) => _loadTasks());
  }

  void _editTask(Task updatedTask) async {
    try {
      await _firestoreService.updateTask(updatedTask);

      // Reschedule notifications if due date is set
      if (updatedTask.dueDate != null) {
        NotificationService.scheduleTaskNotifications(updatedTask);
      }

      _loadTasks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating task: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _toggleTaskStatus(String taskId) async {
    final task = _tasks.firstWhere((t) => t.id == taskId);
    try {
      await _firestoreService.toggleTaskStatus(taskId, task.status);
      _loadTasks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating task: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _logout() {
    setState(() {
      _tasks = [];
      _isLoading = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('To Do List'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ProfileScreen(onLogout: _logout),
                ),
              );
            },
            tooltip: 'Profile',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _tasks.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 80,
                        color: Colors.grey.shade300,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No tasks yet!',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap + to add your first task',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadTasks,
                  child: ListView.builder(
                    itemCount: _tasks.length,
                    itemBuilder: (context, index) {
                      final task = _tasks[index];
                      return Dismissible(
                        key: Key(task.id),
                        background: Container(
                          color: const Color(0xFF8B0000),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.only(left: 20),
                          child: const Row(
                            children: [
                              Icon(Icons.edit, color: Colors.white),
                              SizedBox(width: 8),
                              Text('Edit', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        secondaryBackground: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              SizedBox(width: 8),
                              Icon(Icons.delete, color: Colors.white),
                            ],
                          ),
                        ),
                        confirmDismiss: (direction) async {
                          if (direction == DismissDirection.startToEnd) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => TaskDetailScreen(
                                  task: task,
                                  onEditTask: _onEditTask,
                                  onDeleteTask: _onDeleteTask,
                                  onToggleCompletion: _onToggleCompletion,
                                ),
                              ),
                            );
                            return false;
                          } else {
                            return await showDialog<bool>(
                              context: context,
                              builder: (BuildContext context) {
                                return AlertDialog(
                                  title: const Text('Delete Task'),
                                  content: Text('Are you sure you want to delete "${task.title}"?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(context).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      onPressed: () => Navigator.of(context).pop(true),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        foregroundColor: Colors.white,
                                      ),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                );
                              },
                            );
                          }
                        },
                        onDismissed: (direction) {
                          if (direction == DismissDirection.endToStart) {
                            _onDeleteTask(task.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('${task.title} deleted'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                        child: Card(
                          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: ListTile(
                            leading: task.isOverdue && !task.isCompleted
                                ? const Icon(Icons.warning, color: Colors.red, size: 24)
                                : Icon(_getCategoryIcon(task.category), color: const Color(0xFF8B0000), size: 24),
                            title: Text(
                              task.title,
                              style: TextStyle(
                                decoration: task.isCompleted ? TextDecoration.lineThrough : TextDecoration.none,
                                color: task.isCompleted
                                    ? Colors.grey
                                    : (task.isOverdue ? Colors.red.shade700 : Colors.black),
                                fontWeight: task.isOverdue && !task.isCompleted ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            subtitle: task.dueDate != null
                                ? Row(
                                    children: [
                                      Icon(
                                        Icons.schedule,
                                        size: 12,
                                        color: task.isOverdue ? Colors.red : const Color(0xFF8B0000),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        task.dueDateDisplay,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: task.isOverdue ? Colors.red : const Color(0xFF8B0000),
                                          fontWeight: task.isOverdue ? FontWeight.bold : FontWeight.normal,
                                        ),
                                      ),
                                    ],
                                  )
                                : null,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => TaskDetailScreen(
                                    task: task,
                                    onEditTask: _onEditTask,
                                    onDeleteTask: _onDeleteTask,
                                    onToggleCompletion: _onToggleCompletion,
                                  ),
                                ),
                              ).then((_) => _loadTasks());
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _navigateToNewTask,
        tooltip: 'Add Task',
        child: const Icon(Icons.add),
      ),
    );
  }

  IconData _getCategoryIcon(TaskCategory category) {
    switch (category) {
      case TaskCategory.transportation:
        return Icons.directions_car;
      case TaskCategory.food:
        return Icons.restaurant;
      case TaskCategory.bills:
        return Icons.receipt_long;
      case TaskCategory.bigExpenditure:
        return Icons.attach_money;
      case TaskCategory.medicines:
        return Icons.medical_services;
    }
  }
}
