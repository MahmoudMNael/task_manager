import 'dart:io';

import 'package:flutter/material.dart';
import 'package:task_manager/data/models/local_user.dart';
import 'package:task_manager/data/services/local_database_service.dart';
import 'package:task_manager/data/services/session_storage_service.dart';
import 'package:task_manager/presentation/screens/auth/login_screen.dart';
import 'package:task_manager/presentation/screens/profile/edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final LocalDatabaseService _database = LocalDatabaseService.instance;

  bool _isLoading = true;
  LocalUser? _user;
  int _pendingTasksCount = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final session = await SessionStorageService.instance.readSession();
    if (!mounted) {
      return;
    }

    if (session == null || session.userId.isEmpty) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      return;
    }

    final user = await _database.getUserById(session.userId);
    final allTasks = await _database.getTasksByUserId(session.userId);
    final pendingCount = allTasks.where((t) => !t.isCompleted).length;

    if (!mounted) {
      return;
    }

    setState(() {
      _user = user;
      _pendingTasksCount = pendingCount;
      _isLoading = false;
    });
  }

  String _getAcademicLevelText(int? level) {
    switch (level) {
      case 1:
        return 'First Level';
      case 2:
        return 'Second Level';
      case 3:
        return 'Third Level';
      case 4:
        return 'Fourth Level';
      default:
        return 'N/A';
    }
  }

  Future<void> _navigateToEditProfile() async {
    if (_user == null) return;
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => EditProfileScreen(user: _user!)),
    );

    if (result == true) {
      await _loadProfile();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _user == null
          ? Center(
              child: Text(
                'Failed to load profile',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Profile picture placeholder
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(context).colorScheme.primaryContainer,
                    ),
                    child:
                        (_user!.profileImagePath != null &&
                            _user!.profileImagePath!.isNotEmpty &&
                            File(_user!.profileImagePath!).existsSync())
                        ? ClipOval(
                            child: Image.file(
                              File(_user!.profileImagePath!),
                              fit: BoxFit.cover,
                            ),
                          )
                        : Icon(
                            Icons.person,
                            size: 60,
                            color: Theme.of(
                              context,
                            ).colorScheme.onPrimaryContainer,
                          ),
                  ),
                  const SizedBox(height: 16),

                  // Full name
                  Text(
                    _user!.fullName,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),

                  // Student information card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Student Information',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          // Email
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(width: 100, child: Text('Email:')),
                              Expanded(
                                child: Text(
                                  _user!.email,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Student ID
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(
                                width: 100,
                                child: Text('Student ID:'),
                              ),
                              Expanded(
                                child: Text(
                                  _user!.studentId,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Academic level
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(
                                width: 100,
                                child: Text('Academic Level:'),
                              ),
                              Expanded(
                                child: Text(
                                  _getAcademicLevelText(_user!.academicLevel),
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          // Pending tasks
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Due Tasks:',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _pendingTasksCount.toString(),
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onPrimaryContainer,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Edit profile button
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _navigateToEditProfile,
                      child: const Text('Edit Profile'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
