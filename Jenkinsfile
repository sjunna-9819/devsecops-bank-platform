// Same stages and scripts as .github/workflows/ci.yml. Needs an agent with Docker, Helm,
// minikube and Python. The snyk-token credential is a Jenkins "Secret text".
pipeline {
  agent { label 'docker' }
  options {
    timeout(time: 45, unit: 'MINUTES')
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '30'))
  }
  environment { TAG = "${env.GIT_COMMIT}" }
  stages {
    stage('Check') { steps { sh 'make setup check' } }
    stage('Build and scan') {
      matrix {
        axes { axis { name 'SERVICE'; values 'accounts-api', 'web' } }
        stages {
          stage('Build') { steps { sh 'scripts/build.sh "$SERVICE"' } }
          stage('Scan and gate') {
            steps {
              withCredentials([string(credentialsId: 'snyk-token', variable: 'SNYK_TOKEN')]) {
                sh 'scripts/scan.sh "$SERVICE"'   // single quotes: the shell expands it, not Groovy
              }
            }
          }
        }
      }
    }
    stage('Integration') { steps { sh 'make cluster deploy smoke' } }
    stage('Approve production') {
      when { branch 'main' }
      steps { input message: 'Promote to production?', submitter: 'release-managers' }
    }
  }
  post { always { archiveArtifacts artifacts: 'reports/scan-*/**', allowEmptyArchive: true } }
}
