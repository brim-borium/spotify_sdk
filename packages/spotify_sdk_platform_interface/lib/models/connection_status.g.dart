// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'connection_status.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ConnectionStatus _$ConnectionStatusFromJson(Map<String, dynamic> json) =>
    ConnectionStatus(
      json['message'] as String?,
      json['errorCode'] as String?,
      json['errorDetails'] as String?,
      connected: json['connected'] as bool,
      state: $enumDecodeNullable(
        _$SpotifyConnectionStateEnumMap,
        _readConnectionState(json, 'state'),
      ),
      reconnectAttempt: (json['reconnect_attempt'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$ConnectionStatusToJson(ConnectionStatus instance) =>
    <String, dynamic>{
      'connected': instance.connected,
      'state': _$SpotifyConnectionStateEnumMap[instance.state]!,
      'reconnect_attempt': instance.reconnectAttempt,
      'message': instance.message,
      'errorCode': instance.errorCode,
      'errorDetails': instance.errorDetails,
    };

const _$SpotifyConnectionStateEnumMap = {
  SpotifyConnectionState.connecting: 'connecting',
  SpotifyConnectionState.connected: 'connected',
  SpotifyConnectionState.reconnecting: 'reconnecting',
  SpotifyConnectionState.disconnected: 'disconnected',
};
