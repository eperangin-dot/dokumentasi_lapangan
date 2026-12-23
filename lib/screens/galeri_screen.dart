import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';
import '../widgets/empty_state.dart';
import '../widgets/foto_card.dart';
import 'detail_foto_screen.dart';
import 'kamera_preview_screen.dart';

/// Layar utama: galeri foto dokumentasi lapangan.
class GaleriScreen extends StatefulWidget {
  const GaleriScreen({super.key});

  @override
  State<GaleriScreen> createState() => _GaleriScreenState();
}

class _GaleriScreenState extends State<GaleriScreen> {
  final Set<String> _selectedIds = {};
  final TextEditingController _searchController = TextEditingController();

  bool get _isSelectionMode => _selectedIds.isNotEmpty;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _clearSelection() {
    if (_selectedIds.isEmpty) return;
    setState(_selectedIds.clear);
  }

  void _tampilkanSnackBarAman(String pesan) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(SnackBar(content: Text(pesan)));
    });
  }

  String _labelUrutan(UrutanFoto urutan) {
    switch (urutan) {
      case UrutanFoto.terbaru:
        return 'Terbaru';
      case UrutanFoto.terlama:
        return 'Terlama';
      case UrutanFoto.judulAsc:
        return 'Judul (A-Z)';
      case UrutanFoto.judulDesc:
        return 'Judul (Z-A)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final sedangMemuat = context.select<DokumentasiProvider, bool>(
      (p) => p.sedangMemuat,
    );
    final urutanAktif = context.select<DokumentasiProvider, UrutanFoto>(
      (p) => p.urutan,
    );

    return Scaffold(
      appBar: AppBar(
        leading: _isSelectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Batalkan seleksi',
                onPressed: _clearSelection,
              )
            : null,
        title: Text(
          _isSelectionMode
              ? '${_selectedIds.length} foto terpilih'
              : 'Dokumentasi Lapangan',
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          if (_isSelectionMode)
            IconButton(
              icon: const Icon(Icons.delete),
              tooltip: 'Hapus foto terpilih',
              onPressed: () => _konfirmasiHapusMassal(context),
            )
          else
            PopupMenuButton<UrutanFoto>(
              icon: const Icon(Icons.sort),
              tooltip: 'Urutkan foto',
              initialValue: urutanAktif,
              onSelected: (value) {
                context.read<DokumentasiProvider>().ubahUrutan(value);
              },
              itemBuilder: (popupContext) => UrutanFoto.values
                  .map(
                    (opsi) => PopupMenuItem<UrutanFoto>(
                      value: opsi,
                      child: Row(
                        children: [
                          if (opsi == urutanAktif)
                            const Icon(Icons.check, size: 18)
                          else
                            const SizedBox(width: 18),
                          const SizedBox(width: 8),
                          Text(_labelUrutan(opsi)),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
      body: Consumer<DokumentasiProvider>(
        builder: (context, provider, child) {
          if (provider.kosong) {
            if (_selectedIds.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _clearSelection();
              });
            }
            return const EmptyState();
          }

          final daftarTampil = provider.filteredFoto;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (context, value, _) {
                    return TextField(
                      controller: _searchController,
                      onChanged: (text) {
                        context.read<DokumentasiProvider>().cari(text);
                      },
                      decoration: InputDecoration(
                        hintText: 'Cari berdasarkan judul foto...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: value.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  context.read<DokumentasiProvider>().cari('');
                                },
                              ),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: daftarTampil.isEmpty
                    ? const Center(child: Text('Foto tidak ditemukan'))
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 0.85,
                            ),
                        itemCount: daftarTampil.length,
                        itemBuilder: (context, indeks) {
                          final foto = daftarTampil[indeks];
                          final isSelected = _selectedIds.contains(foto.id);

                          final card = FotoCard(
                            key: ValueKey('card_${foto.id}'),
                            foto: foto,
                            selectionMode: _isSelectionMode,
                            isSelected: isSelected,
                            onTap: () {
                              if (_isSelectionMode) {
                                _toggleSelection(foto.id);
                              } else {
                                _bukaDetail(context, foto);
                              }
                            },
                            onLongPress: () {
                              if (_isSelectionMode) {
                                _toggleSelection(foto.id);
                              } else {
                                _tampilkanOpsi(context, provider, foto);
                              }
                            },
                          );

                          if (_isSelectionMode) return card;

                          return Dismissible(
                            key: ValueKey('dismiss_${foto.id}'),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              color: Colors.red,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 16),
                              child: const Icon(
                                Icons.delete,
                                color: Colors.white,
                              ),
                            ),
                            confirmDismiss: (_) =>
                                _konfirmasiHapus(context, foto),
                            onDismissed: (_) {
                              provider.hapusFoto(foto.id);
                              _tampilkanSnackBarAman(
                                'Foto "${foto.judul}" dihapus',
                              );
                            },
                            child: card,
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: _isSelectionMode
          ? null
          : FloatingActionButton(
              onPressed: sedangMemuat
                  ? null
                  : () => _tampilkanPilihanSumber(context),
              tooltip: 'Tambah foto',
              child: sedangMemuat
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.add_a_photo),
            ),
    );
  }

  void _tampilkanOpsi(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility),
              title: const Text('Lihat Detail'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _bukaDetail(context, foto);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Ubah Judul'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  _tampilkanDialogUbahJudul(context, provider, foto);
                });
              },
            ),
            ListTile(
              leading: const Icon(Icons.check_box_outlined),
              title: const Text('Pilih Foto'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _toggleSelection(foto.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Hapus Foto'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final yakin = await _konfirmasiHapus(context, foto);
                if (yakin && mounted) {
                  provider.hapusFoto(foto.id);
                  _tampilkanSnackBarAman('Foto "${foto.judul}" dihapus');
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _tampilkanDialogUbahJudul(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) async {
    final controller = TextEditingController(text: foto.judul);
    String? pesanError;

    final judulBaru = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: const Text('Ubah Judul'),
          content: TextField(
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Judul foto',
              errorText: pesanError,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (value) {
              final trimmed = value.trim();
              if (trimmed.isEmpty) {
                setStateDialog(() => pesanError = 'Judul tidak boleh kosong');
                return;
              }
              Navigator.of(dialogContext).pop(trimmed);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                final trimmed = controller.text.trim();
                if (trimmed.isEmpty) {
                  setStateDialog(() => pesanError = 'Judul tidak boleh kosong');
                  return;
                }
                Navigator.of(dialogContext).pop(trimmed);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    controller.dispose();

    if (judulBaru == null || !mounted) return;

    provider.ubahJudul(foto.id, judulBaru);
    _tampilkanSnackBarAman('Judul foto diperbarui');
  }

  Future<void> _konfirmasiHapusMassal(BuildContext context) async {
    final jumlah = _selectedIds.length;
    final yakin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto Terpilih'),
        content: Text('Hapus $jumlah foto terpilih dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (yakin != true || !mounted) return;

    final idsToDelete = Set<String>.from(_selectedIds);
    context.read<DokumentasiProvider>().hapusBanyak(idsToDelete);
    _clearSelection();
    _tampilkanSnackBarAman('$jumlah foto dihapus');
  }

  void _bukaDetail(BuildContext context, FotoDokumentasi foto) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailFotoScreen(foto: foto, pathFoto: foto.pathFoto),
      ),
    );
  }

  Future<bool> _konfirmasiHapus(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto'),
        content: Text('Hapus foto "${foto.judul}" dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return hasil ?? false;
  }

  void _tampilkanPilihanSumber(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.videocam),
              title: const Text('Kamera Langsung (Live Preview)'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final tersimpan = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => const KameraPreviewScreen(),
                  ),
                );
                if (tersimpan == true && mounted) {
                  _tampilkanSnackBarAman('Foto tersimpan dari kamera langsung');
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Ambil dari Kamera'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _tambahFoto(
    BuildContext context, {
    required bool dariKamera,
  }) async {
    final status = dariKamera ? await mintaIzinKamera() : StatusIzin.diizinkan;

    if (!mounted) return;

    if (status == StatusIzin.ditolak) {
      _tampilkanSnackBarAman('Izin ditolak. Aktifkan izin untuk melanjutkan.');
      return;
    }

    if (status == StatusIzin.ditolakPermanen) {
      await _tampilkanDialogPengaturan(context);
      return;
    }

    if (!mounted) return;
    final provider = context.read<DokumentasiProvider>();
    if (dariKamera) {
      await provider.tambahDariKamera();
    } else {
      await provider.tambahDariGaleri();
    }
  }

  Future<void> _tampilkanDialogPengaturan(BuildContext context) async {
    final buka = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Izin Diperlukan'),
        content: const Text(
          'Izin kamera/galeri ditolak permanen. '
          'Aktifkan izin melalui Pengaturan aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Nanti'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );

    if (buka ?? false) await bukaPengaturanAplikasi();
  }
}
