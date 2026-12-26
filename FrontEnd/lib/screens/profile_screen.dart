import 'package:flutter/material.dart';

import '../theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 25, 20, 20),
      children: [
        Text('Profile', style: Theme.of(context).textTheme.displaySmall),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: mint,
                  backgroundImage: NetworkImage(
                    'https://i.pravatar.cc/150?img=12',
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'John Beekeeper',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      'Apiary manager',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Card(
          child: Column(
            children: const [
              ListTile(
                leading: Icon(Icons.cloud_outlined, color: forest),
                title: Text('API connection'),
                subtitle: Text('Django REST API ready'),
                trailing: Icon(Icons.check_circle, color: forest),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
