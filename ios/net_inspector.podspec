Pod::Spec.new do |s|
  s.name             = 'net_inspector'
  s.version          = '0.1.0'
  s.summary          = 'In-app HTTP inspector for Flutter'
  s.description      = 'In-app HTTP inspector for Flutter apps on Android and iOS.'
  s.homepage         = 'https://pub.dev/packages/net_inspector'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'Ritik Patle' => 'ritikpatle@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'net_inspector/Sources/net_inspector/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '15.0'
  s.swift_version    = '5.0'
  s.frameworks       = 'CoreMotion'
end
