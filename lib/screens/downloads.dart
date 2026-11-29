import 'package:flutter/material.dart';

import '../models/music.dart';
import '../services/download_service.dart';
import '../services/file_service.dart';
import '../theme/app_theme.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final TextEditingController _urlController = TextEditingController();
  final DownloadService _downloads = DownloadService();
  final FileService _files = FileService();

  String _format = 'MP3';
  bool _checking = false;

  /// Downloads em andamento, por id.
  final Map<String, DownloadItem> _active = {};

  List<DownloadItem> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final history = List<DownloadItem>.from(await _downloads.loadHistory());
    if (!mounted) return;
    setState(() => _history = history);
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _start() async {
    if (_checking) return;

    final text = _urlController.text.trim();
    if (text.isEmpty) {
      _showMessage('Cole a URL do arquivo.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _checking = true);

    try {
      final check = await _downloads.checkUrl(text);

      final expected = _format == 'MP3' ? MediaKind.audio : MediaKind.video;
      if (check.kind != expected) {
        _showMessage(
          check.kind == MediaKind.audio
              ? 'Esse link é de áudio. Selecione MP3.'
              : 'Esse link é de vídeo. Selecione MP4.',
        );
        return;
      }

      if (mounted) {
        setState(() => _checking = false);
        _urlController.clear();
      }

      final result = await _downloads.download(
        check,
        onUpdate: (item) {
          if (!mounted) return;
          setState(() => _active[item.id] = item);
        },
      );

      await _files.addToLibrary([result.music]);
      _showMessage('Download concluído e adicionado à biblioteca.');
    } on DownloadException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('Ocorreu um erro inesperado.');
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
          _active.removeWhere(
            (_, item) =>
                item.status != DownloadStatus.downloading &&
                item.status != DownloadStatus.checking,
          );
        });
        await _loadHistory();
      }
    }
  }

  Future<void> _clearHistory() async {
    await _downloads.clearHistory();
    await _loadHistory();
  }

  String _statusLabel(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.checking:
        return 'Verificando';
      case DownloadStatus.downloading:
        return 'Baixando';
      case DownloadStatus.completed:
        return 'Concluído';
      case DownloadStatus.failed:
        return 'Falhou';
      case DownloadStatus.canceled:
        return 'Cancelado';
    }
  }

  IconData _statusIcon(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.completed:
        return Icons.check_circle_rounded;
      case DownloadStatus.failed:
        return Icons.error_rounded;
      case DownloadStatus.canceled:
        return Icons.cancel_rounded;
      default:
        return Icons.downloading_rounded;
    }
  }

  Color _statusColor(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.completed:
        return AppTheme.cyan;
      case DownloadStatus.failed:
        return const Color(0xFFFF5252);
      default:
        return AppTheme.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeItems = _active.values.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // Entrada de URL
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.glowBox(radius: AppTheme.radiusLarge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Adicionar por URL',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Use apenas links de arquivos que você tem autorização para baixar.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _start(),
                  decoration: InputDecoration(
                    hintText: 'Cole a URL do arquivo',
                    prefixIcon: const Icon(
                      Icons.link_rounded,
                      color: AppTheme.textSecondary,
                    ),
                    suffixIcon: IconButton(
                      onPressed: () => _urlController.clear(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      'Formato',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(width: 12),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'MP3', label: Text('MP3')),
                        ButtonSegment(value: 'MP4', label: Text('MP4')),
                      ],
                      selected: {_format},
                      onSelectionChanged: (value) =>
                          setState(() => _format = value.first),
                      style: ButtonStyle(
                        foregroundColor:
                            WidgetStateProperty.resolveWith((states) {
                          return states.contains(WidgetState.selected)
                              ? const Color(0xFF00252B)
                              : AppTheme.textPrimary;
                        }),
                        backgroundColor:
                            WidgetStateProperty.resolveWith((states) {
                          return states.contains(WidgetState.selected)
                              ? AppTheme.cyan
                              : Colors.transparent;
                        }),
                        side: WidgetStatePropertyAll(
                          BorderSide(color: AppTheme.cyan.withOpacity(0.3)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _checking ? null : _start,
                    icon: _checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded),
                    label: Text(
                      _checking ? 'Verificando...' : 'Verificar e baixar',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Em andamento
          Text(
            'Em andamento',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (activeItems.isEmpty)
            const _EmptyBox(
              icon: Icons.downloading_rounded,
              message: 'Nenhum download em andamento.',
            )
          else
            for (final item in activeItems) ...[
              _ActiveTile(
                item: item,
                statusLabel: _statusLabel(item.status),
                onCancel: () => _downloads.cancel(item.id),
              ),
              const SizedBox(height: 8),
            ],
          const SizedBox(height: 16),

          // Histórico
          Row(
            children: [
              Expanded(
                child: Text(
                  'Histórico',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (_history.isNotEmpty)
                TextButton(
                  onPressed: _clearHistory,
                  child: const Text('Limpar'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_history.isEmpty)
            const _EmptyBox(
              icon: Icons.history_rounded,
              message: 'Seu histórico de downloads aparecerá aqui.',
            )
          else
            for (final item in _history) ...[
              _HistoryTile(
                item: item,
                statusLabel: _statusLabel(item.status),
                icon: _statusIcon(item.status),
                color: _statusColor(item.status),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _ActiveTile extends StatelessWidget {
  final DownloadItem item;
  final String statusLabel;
  final VoidCallback onCancel;

  const _ActiveTile({
    required this.item,
    required this.statusLabel,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (item.progress * 100).round();
    final inProgress = item.status == DownloadStatus.downloading;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.glowBox(radius: AppTheme.radiusMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                item.kind == MediaKind.video
                    ? Icons.movie_rounded
                    : Icons.music_note_rounded,
                color: AppTheme.cyan,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (inProgress)
                IconButton(
                  tooltip: 'Cancelar',
                  onPressed: onCancel,
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppTheme.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: item.progress > 0 ? item.progress : null,
            minHeight: 5,
            borderRadius: BorderRadius.circular(8),
            color: AppTheme.cyan,
            backgroundColor: AppTheme.cyan.withOpacity(0.2),
          ),
          const SizedBox(height: 6),
          Text(
            item.progress > 0 ? '$statusLabel • $percent%' : statusLabel,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final DownloadItem item;
  final String statusLabel;
  final IconData icon;
  final Color color;

  const _HistoryTile({
    required this.item,
    required this.statusLabel,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: AppTheme.cyan.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  statusLabel,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyBox extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyBox({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: AppTheme.cyan.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.textSecondary, size: 32),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
