#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint spotify_sdk.podspec' to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'spotify_sdk_ios'
  s.version          = '5.0.0-dev.2'
  s.summary          = 'iOS implementation of the spotify_sdk Flutter plugin.'
  s.description      = <<-DESC
iOS implementation of the spotify_sdk Flutter plugin bridging SpotifyiOS.xcframework and silent ASWebAuthenticationSession PKCE.
                       DESC
  s.homepage         = 'https://github.com/brim-borium/spotify_sdk'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'brim-borium' => 'https://github.com/brim-borium/spotify_sdk' }
  s.source           = { :path => '.' }
  s.source_files = 'spotify_sdk_ios/Classes/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'
  s.ios.deployment_target = '13.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
  s.prepare_command = './prepare-iOS-SDK.sh'
  s.vendored_frameworks = 'spotify_sdk_ios/ios-sdk/SpotifyiOS.xcframework'
  s.preserve_paths = 'spotify_sdk_ios/ios-sdk/SpotifyiOS.xcframework'
  end
