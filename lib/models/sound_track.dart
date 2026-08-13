import 'package:flutter/material.dart';

/// Un suono ambientale riproducibile in loop.
class SoundTrack {
  final String id;
  final String name;
  final String asset;
  final IconData icon;

  const SoundTrack({
    required this.id,
    required this.name,
    required this.asset,
    required this.icon,
  });
}

/// I suoni disponibili nella prima versione.
const List<SoundTrack> kSoundTracks = [
  SoundTrack(
    id: 'white_noise',
    name: 'Rumore bianco',
    asset: 'assets/audio/white_noise.wav',
    icon: Icons.grain,
  ),
  SoundTrack(
    id: 'rain',
    name: 'Pioggia leggera',
    asset: 'assets/audio/rain.wav',
    icon: Icons.water_drop_outlined,
  ),
  SoundTrack(
    id: 'waves',
    name: 'Onde del mare',
    asset: 'assets/audio/waves.wav',
    icon: Icons.waves,
  ),
  SoundTrack(
    id: 'wind',
    name: 'Vento',
    asset: 'assets/audio/wind.wav',
    icon: Icons.air,
  ),
  SoundTrack(
    id: 'birds',
    name: 'Canto uccelli',
    asset: 'assets/audio/birds.wav',
    icon: Icons.flutter_dash,
  ),
];
