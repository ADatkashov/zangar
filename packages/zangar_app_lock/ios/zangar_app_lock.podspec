#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint zangar_app_lock.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'zangar_app_lock'
  s.version          = '0.1.0'
  s.summary          = 'Local biometric unlock of a stored ZANGAR session.'
  s.description      = <<-DESC
Local biometric unlock of a stored ZANGAR session.
                       DESC
  s.homepage         = 'https://github.com/ADatkashov/zangar'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'ZANGAR' => 'noreply@zangar.kz' }
  s.source           = { :path => '.' }
  s.source_files = 'zangar_app_lock/Sources/zangar_app_lock/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

end
