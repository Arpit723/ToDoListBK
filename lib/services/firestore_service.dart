import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/task.dart';
import '../models/user_profile.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Collection references
  CollectionReference get _usersCollection => _db.collection('users');
  CollectionReference get _tasksCollection => _db.collection('tasks');

  // ==================== USER OPERATIONS ====================

  // Get user document reference
  DocumentReference _getUserDoc(String userId) {
    return _usersCollection.doc(userId);
  }

  // Create or update user profile
  Future<void> saveUserProfile(UserProfile profile) async {
    try {
      await _getUserDoc(profile.uid).set(profile.toJson(), SetOptions(merge: true));
    } catch (e) {
      throw 'Failed to save user profile: $e';
    }
  }

  // Get user profile
  Future<UserProfile?> getUserProfile(String userId) async {
    try {
      final doc = await _getUserDoc(userId).get();
      if (doc.exists) {
        return UserProfile.fromJson(doc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      throw 'Failed to get user profile: $e';
    }
  }

  // Update user profile
  Future<void> updateUserProfile(String userId, Map<String, dynamic> data) async {
    try {
      await _getUserDoc(userId).update(data);
    } catch (e) {
      throw 'Failed to update user profile: $e';
    }
  }

  // Update user's last login time
  Future<void> updateLastLogin(String userId) async {
    try {
      await _getUserDoc(userId).update({
        'lastLogin': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      // Silently fail for last login update
    }
  }

  // ==================== TASK OPERATIONS ====================

  // Get tasks for a specific user (real-time stream)
  Stream<List<Task>> getUserTasksStream(String userId) {
    return _tasksCollection
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return Task.fromJson(doc.data() as Map<String, dynamic>);
      }).toList();
    });
  }

  // Get tasks for a specific user (one-time fetch)
  Future<List<Task>> getUserTasks(String userId) async {
    try {
      final snapshot = await _tasksCollection
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        return Task.fromJson(doc.data() as Map<String, dynamic>);
      }).toList();
    } catch (e) {
      throw 'Failed to get tasks: $e';
    }
  }

  // Get a single task by ID
  Future<Task?> getTask(String taskId) async {
    try {
      final doc = await _tasksCollection.doc(taskId).get();
      if (doc.exists) {
        return Task.fromJson(doc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      throw 'Failed to get task: $e';
    }
  }

  // Create a new task
  Future<void> createTask(Task task) async {
    try {
      await _tasksCollection.doc(task.id).set(task.toJson());
    } catch (e) {
      throw 'Failed to create task: $e';
    }
  }

  // Update an existing task
  Future<void> updateTask(Task task) async {
    try {
      await _tasksCollection.doc(task.id).update(task.toJson());
    } catch (e) {
      throw 'Failed to update task: $e';
    }
  }

  // Update specific fields of a task
  Future<void> updateTaskFields(String taskId, Map<String, dynamic> data) async {
    try {
      await _tasksCollection.doc(taskId).update(data);
    } catch (e) {
      throw 'Failed to update task: $e';
    }
  }

  // Delete a task
  Future<void> deleteTask(String taskId) async {
    try {
      await _tasksCollection.doc(taskId).delete();
    } catch (e) {
      throw 'Failed to delete task: $e';
    }
  }

  // Toggle task status (assigned -> started -> completed)
  Future<void> toggleTaskStatus(String taskId, TaskStatus currentStatus) async {
    TaskStatus newStatus;
    switch (currentStatus) {
      case TaskStatus.assigned:
        newStatus = TaskStatus.started;
        break;
      case TaskStatus.started:
        newStatus = TaskStatus.completed;
        break;
      case TaskStatus.completed:
        newStatus = TaskStatus.assigned;
        break;
    }

    await updateTaskFields(taskId, {'status': newStatus.name});
  }

  // Get tasks by status for a user
  Stream<List<Task>> getUserTasksByStatus(String userId, TaskStatus status) {
    return _tasksCollection
        .where('userId', isEqualTo: userId)
        .where('status', isEqualTo: status.name)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return Task.fromJson(doc.data() as Map<String, dynamic>);
      }).toList();
    });
  }

  // Get tasks by category for a user
  Stream<List<Task>> getUserTasksByCategory(String userId, TaskCategory category) {
    return _tasksCollection
        .where('userId', isEqualTo: userId)
        .where('category', isEqualTo: category.name)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return Task.fromJson(doc.data() as Map<String, dynamic>);
      }).toList();
    });
  }

  // Get overdue tasks for a user
  Future<List<Task>> getOverdueTasks(String userId) async {
    try {
      final now = DateTime.now();
      final snapshot = await _tasksCollection
          .where('userId', isEqualTo: userId)
          .where('dueDate', isLessThan: now.toIso8601String())
          .where('status', isNotEqualTo: TaskStatus.completed.name)
          .get();

      return snapshot.docs.map((doc) {
        return Task.fromJson(doc.data() as Map<String, dynamic>);
      }).toList();
    } catch (e) {
      throw 'Failed to get overdue tasks: $e';
    }
  }

  // Delete all tasks for a user (useful for account deletion)
  Future<void> deleteUserTasks(String userId) async {
    try {
      final snapshot = await _tasksCollection
          .where('userId', isEqualTo: userId)
          .get();

      final batch = _db.batch();
      for (var doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } catch (e) {
      throw 'Failed to delete user tasks: $e';
    }
  }

  // Delete user profile and all associated data
  Future<void> deleteUserData(String userId) async {
    try {
      // Delete all tasks first
      await deleteUserTasks(userId);
      // Then delete user profile
      await _getUserDoc(userId).delete();
    } catch (e) {
      throw 'Failed to delete user data: $e';
    }
  }
}
