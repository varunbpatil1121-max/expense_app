pipeline {
    // Build inside a Flutter image (Flutter + Android SDK), so the Jenkins
    // machine needs only Docker. Setup: jenkins/Dockerfile.
    agent {
        docker {
            image 'ghcr.io/cirruslabs/flutter:stable'
            // linux/amd64: Android's CMake/NDK tools only exist for x86_64
            // Linux (Docker Desktop runs it with Rosetta on Apple Silicon).
            // root: the Flutter SDK in the image belongs to root.
            // Named volumes keep Gradle and pub downloads between builds.
            args '--platform linux/amd64 -u root -v flutter-gradle-cache-amd64:/root/.gradle -v flutter-pub-cache-amd64:/root/.pub-cache'
        }
    }

    parameters {
        booleanParam(
            name: 'SIGN_WITH_UPLOAD_KEY',
            defaultValue: false,
            description: 'Sign with the Play upload key (needs the expense-app-keystore, expense-app-store-password and expense-app-key-password credentials). Off: signed with the debug key, fine for installing on a phone.'
        )
    }

    options {
        timeout(time: 60, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    environment {
        CI = 'true'
        BOT = 'true'
        PUB_ENVIRONMENT = 'bot.jenkins'
        FLUTTER_SUPPRESS_ANALYTICS = 'true'
    }

    stages {
        stage('Flutter Version') {
            steps {
                sh 'flutter --version'
            }
        }

        stage('Get Dependencies') {
            steps {
                sh 'flutter pub get'
            }
        }

        stage('Build AAB and APK') {
            steps {
                script {
                    if (params.SIGN_WITH_UPLOAD_KEY) {
                        withCredentials([
                            file(credentialsId: 'expense-app-keystore', variable: 'KEYSTORE_FILE'),
                            string(credentialsId: 'expense-app-store-password', variable: 'STORE_PASSWORD'),
                            string(credentialsId: 'expense-app-key-password', variable: 'KEY_PASSWORD')
                        ]) {
                            // key.properties is git-ignored; removed again after the build
                            sh '''
                                cat > android/key.properties <<EOF
storePassword=$STORE_PASSWORD
keyPassword=$KEY_PASSWORD
keyAlias=expense_app_upload
storeFile=$KEYSTORE_FILE
EOF
                                flutter build appbundle --release
                                flutter build apk --release
                                rm -f android/key.properties
                            '''
                        }
                    } else {
                        // No key.properties: build.gradle.kts signs with the debug key
                        sh '''
                            rm -f android/key.properties
                            flutter build appbundle --release
                            flutter build apk --release
                        '''
                    }
                }
            }
        }
    }

    post {
        success {
            archiveArtifacts artifacts: 'build/app/outputs/bundle/release/app-release.aab, build/app/outputs/flutter-apk/app-release.apk', fingerprint: true
        }
        always {
            // Files were written as root; give them back to the jenkins user
            // (uid 1000) so the next checkout can clean the workspace
            sh 'rm -f android/key.properties; chown -R 1000:1000 . || true'
        }
        failure {
            echo 'Pipeline failed. Check console output for details.'
        }
    }
}
