import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';

/// Halaman pratinjau kamera langsung menggunakan package `camera`.
class KameraPreviewScreen extends StatefulWidget {
  const KameraPreviewScreen({super.key});

  @override
  State<KameraPreviewScreen> createState() => _KameraPreviewScreenState();
}

class _KameraPreviewScreenState extends State<KameraPreviewScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _sedangInisialisasi = true;
  bool _sedangMengambil = false;
  StatusIzin? _statusIzin;
  String? _pesanError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _inisialisasiKamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      controller.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      _inisialisasiKamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _inisialisasiKamera() async {
    setState(() {
      _sedangInisialisasi = true;
      _pesanError = null;
    });

    final status = await mintaIzinKamera();
    if (!mounted) return;

    _statusIzin = status;
    if (status == StatusIzin.ditolak) {
      setState(() {
        _sedangInisialisasi = false;
        _pesanError =
            'Izin kamera ditolak. Izinkan kamera untuk melihat pratinjau.';
      });
      return;
    }

    if (status == StatusIzin.ditolakPermanen) {
      setState(() {
        _sedangInisialisasi = false;
        _pesanError = 'Izin kamera ditolak permanen. Aktifkan melalui Pengaturan aplikasi.';
      });
      return;
    }

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() {
          _sedangInisialisasi = false;
          _pesanError = 'Tidak ada kamera yang terdeteksi pada perangkat.';
        });
        return;
      }

      final kameraBelakang = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        kameraBelakang,
        ResolutionPreset.medium,
        enableAudio: false,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _sedangInisialisasi = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sedangInisialisasi = false;
        _pesanError = 'Gagal menginisialisasi kamera: $e';
      });
    }
  }

  Future<void> _ambilFoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _sedangMengambil) {
      return;
    }

    setState(() => _sedangMengambil = true);
    try {
      final XFile file = await controller.takePicture();
      if (!mounted) return;

      final fotoBaru = FotoDokumentasi.dariPath(file.path);
      context.read<DokumentasiProvider>().tambahFoto(fotoBaru);

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
    } finally {
      if (mounted) {
        setState(() => _sedangMengambil = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Kamera Langsung'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: _sedangInisialisasi
          ? const Center(child: CircularProgressIndicator())
          : _pesanError != null
          ? _buildErrorState()
          : (controller != null && controller.value.isInitialized)
          ? Stack(
              fit: StackFit.expand,
              children: [
                Center(child: CameraPreview(controller)),
                Positioned(
                  bottom: 32,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: FloatingActionButton.large(
                      onPressed: _sedangMengambil ? null : _ambilFoto,
                      tooltip: 'Ambil foto',
                      child: _sedangMengambil
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Icon(Icons.camera_alt, size: 32),
                    ),
                  ),
                ),
              ],
            )
          : const Center(
              child: Text(
                'Kamera belum siap',
                style: TextStyle(color: Colors.white),
              ),
            ),
    );
  }

  Widget _buildErrorState() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography, color: Colors.white70, size: 64),
            const SizedBox(height: 16),
            Text(
              _pesanError!,
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (_statusIzin == StatusIzin.ditolakPermanen)
              ElevatedButton.icon(
                onPressed: bukaPengaturanAplikasi,
                icon: const Icon(Icons.settings),
                label: const Text('Buka Pengaturan'),
              )
            else
              ElevatedButton.icon(
                onPressed: _inisialisasiKamera,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
          ],
        ),
      ),
    );
  }
}
