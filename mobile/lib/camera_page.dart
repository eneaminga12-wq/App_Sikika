import 'dart:io' show File;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class CapturePage extends StatefulWidget {
  const CapturePage({super.key, required this.sw});
  final bool sw;
  @override
  State<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends State<CapturePage> with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  String? _error;
  bool _loading = true, _capturing = false;
  int _generation = 0;
  String tr(String en, String sw) => widget.sw ? sw : en;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start([CameraDescription? selected]) async {
    final gen = ++_generation;
    final prev = _controller;
    if (mounted) {
      setState(() {
        _controller = null;
        _loading = true;
        _error = null;
      });
    }
    await prev?.dispose();
    CameraController? next;
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        throw CameraException('no-cameras', 'No camera found.');
      }
      final cam = selected ??
          _cameras.firstWhere(
            (c) => c.lensDirection == CameraLensDirection.front,
            orElse: () => _cameras.first,
          );
      next = CameraController(cam, ResolutionPreset.medium, enableAudio: false);
      await next.initialize();
      if (!mounted || gen != _generation) {
        await next.dispose();
        return;
      }
      setState(() {
        _controller = next;
        _loading = false;
      });
    } catch (e) {
      await next?.dispose();
      if (mounted && gen == _generation) {
        setState(() {
          _loading = false;
          _error = tr(
            'Camera unavailable. Check permission or use an image.',
            'Kamera haipatikani. Hakiki ruhusa au tumia picha.',
          );
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Browsers report inactive for permission prompts and focus changes.
    final away = kIsWeb
        ? state == AppLifecycleState.hidden || state == AppLifecycleState.paused
        : state == AppLifecycleState.inactive ||
            state == AppLifecycleState.paused;
    if (away) {
      _generation++;
      final c = _controller;
      _controller = null;
      c?.dispose();
      if (mounted) setState(() => _loading = true);
    } else if (state == AppLifecycleState.resumed &&
        mounted &&
        (!kIsWeb || (_controller == null && _loading))) {
      _start();
    }
  }

  Future<void> _capture() async {
    final c = _controller;
    if (c == null || _capturing || !c.value.isInitialized) return;
    setState(() => _capturing = true);
    XFile? file;
    try {
      file = await c.takePicture();
      final Uint8List data = await file.readAsBytes();
      if (mounted) Navigator.pop(context, data);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = tr(
            'Could not capture photo. Try again.',
            'Imeshindwa kunasa picha. Jaribu tena.',
          ),
        );
      }
    } finally {
      if (file != null && !kIsWeb) {
        try {
          await File(file.path).delete();
        } catch (_) {}
      }
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  void dispose() {
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Scaffold(
      backgroundColor: const Color(0xff123b4a),
      appBar: AppBar(title: Text(tr('Capture a sign', 'Nasa ishara'))),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : c == null
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.videocam_off_outlined,
                                  size: 54,
                                  color: Colors.white70,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _error ?? 'Camera unavailable',
                                  style: const TextStyle(color: Colors.white),
                                  textAlign: TextAlign.center,
                                ),
                                TextButton(
                                  onPressed: () => _start(),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xff8bf5dc),
                                  ),
                                  child: Text(tr('Try again', 'Jaribu tena')),
                                ),
                              ],
                            ),
                          )
                        : Stack(
                            alignment: Alignment.center,
                            children: [
                              CameraPreview(c),
                              IgnorePointer(
                                child: Container(
                                  width: 210,
                                  height: 230,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: const Color(0xff8bf5dc),
                                      width: 2,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ],
                          ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr(
                  'One hand • hold still • keep all fingers visible',
                  'Mkono mmoja • tulia • onyesha vidole vyote',
                ),
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
            ),
            if (_error != null && c != null)
              Text(_error!, style: const TextStyle(color: Colors.white)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Row(
                children: [
                  if (c != null && _cameras.length > 1)
                    IconButton(
                      onPressed: _capturing
                          ? null
                          : () => _start(
                                _cameras.firstWhere(
                                  (x) => x.name != c.description.name,
                                ),
                              ),
                      icon: const Icon(
                        Icons.cameraswitch_outlined,
                        color: Colors.white,
                      ),
                      tooltip: tr('Switch camera', 'Badili kamera'),
                    ),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: c == null || _capturing ? null : _capture,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(
                        _capturing
                            ? tr('Capturing…', 'Inanasa…')
                            : tr('Capture image', 'Nasa picha'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
