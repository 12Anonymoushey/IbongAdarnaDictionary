import 'package:flutter/material.dart';

import '../../data/database_helper.dart';
import '../../services/delta_sync_service.dart';
import '../../widgets/frosted_glass.dart';
import '../growth/analytics_service.dart';
import '../pilak/pilak_service.dart';
import '../search/word_card.dart';

class SavesScreen extends StatefulWidget {
  const SavesScreen({super.key});

  @override
  State<SavesScreen> createState() => _SavesScreenState();
}

class _SavesScreenState extends State<SavesScreen> {
  late Future<List<Map<String, Object?>>> _savedWords;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _savedWords = DatabaseHelper.instance.getSavedWords();
  }

  Future<void> _refresh() async {
    await DeltaSyncService.instance.syncFromPull();
    setState(_reload);
    try {
      await _savedWords;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hindi na-refresh ang mga nakaimbak na salita: $error'),
        ),
      );
    }
  }

  Widget _buildMessageView(Widget message) {
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        children: [
          SizedBox(
            height: constraints.maxHeight,
            child: Center(child: message),
          ),
        ],
      ),
    );
  }

  Future<void> _openWord(
    Map<String, Object?> word,
    VoidCallback openContainer,
  ) async {
    try {
      await PilakService.instance.spendAdarnaHeartForWord();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hindi mabuksan ang salita: $error')),
        );
      }
      return;
    }
    final term = word['term'] as String?;
    if (term != null) {
      try {
        await AnalyticsService.instance.recordVocabularyInteraction(term);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Hindi naitala ang paghahanap: $error')),
          );
        }
      }
    }
    if (!mounted) return;
    openContainer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Mga Nakaimbak na Salita'),
        centerTitle: true,
      ),
      body: MagneticRefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Map<String, Object?>>>(
          future: _savedWords,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _buildMessageView(
                FrostedGoldSurface(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Hindi mabuksan ang mga nakaimbak na salita: ${snapshot.error}',
                    ),
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return _buildMessageView(
                const Center(child: CircularProgressIndicator()),
              );
            }
            final words = snapshot.data!;
            if (words.isEmpty) {
              return _buildMessageView(
                const FrostedGoldSurface(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Dito makikita ang mga salitang itatala mo.'),
                  ),
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: words.length,
              itemBuilder: (context, index) => WordCard(
                word: words[index],
                onTap: (openContainer) =>
                    _openWord(words[index], openContainer),
                onClosed: () {
                  if (mounted) setState(_reload);
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
