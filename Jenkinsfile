// ──────────────────────────────────────────────────────────────────────────────
// Jenkinsfile — Declarative CI/CD Pipeline
// Crypto Sentiment & Price Ticker
//
// Triggered by GitHub Webhook on push to 'main' branch.
// Stages: Checkout → Build Docker Image → Push to Docker Hub → Deploy to AWS EB
// ──────────────────────────────────────────────────────────────────────────────

pipeline {
    agent any

    environment {
        // ── Docker Hub ──
        DOCKER_IMAGE      = 'yourdockerhubusername/crypto-ticker'
        DOCKER_TAG        = "${BUILD_NUMBER}"
        DOCKER_CREDENTIALS = 'docker-hub-credentials'   // Jenkins credential ID

        // ── AWS / Elastic Beanstalk ──
        AWS_CREDENTIALS    = 'aws-credentials'           // Jenkins credential ID
        AWS_REGION         = 'us-east-1'
        EB_APP_NAME        = 'crypto-ticker'
        EB_ENV_NAME        = 'crypto-ticker-env'
        S3_BUCKET          = 'crypto-ticker-eb-deploy'   // For EB version artifacts
    }

    options {
        timestamps()
        timeout(time: 30, unit: 'MINUTES')
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    triggers {
        // GitHub webhook trigger — fires on every push
        githubPush()
    }

    stages {
        // ──────────────────────────────────────────────────────────────────
        // Stage 1: Checkout Source Code
        // ──────────────────────────────────────────────────────────────────
        stage('Checkout') {
            steps {
                checkout scm
                echo "✅ Source checked out — Branch: ${env.BRANCH_NAME ?: 'main'}"
            }
        }

        // ──────────────────────────────────────────────────────────────────
        // Stage 2: Build Docker Image
        // ──────────────────────────────────────────────────────────────────
        stage('Build Docker Image') {
            steps {
                script {
                    echo "🐳 Building Docker image: ${DOCKER_IMAGE}:${DOCKER_TAG}"
                    docker.build("${DOCKER_IMAGE}:${DOCKER_TAG}")
                    docker.build("${DOCKER_IMAGE}:latest")
                }
            }
        }

        // ──────────────────────────────────────────────────────────────────
        // Stage 3: Push to Docker Hub
        // ──────────────────────────────────────────────────────────────────
        stage('Push to Docker Hub') {
            steps {
                script {
                    echo "📦 Pushing image to Docker Hub..."
                    docker.withRegistry('https://index.docker.io/v1/', DOCKER_CREDENTIALS) {
                        docker.image("${DOCKER_IMAGE}:${DOCKER_TAG}").push()
                        docker.image("${DOCKER_IMAGE}:latest").push()
                    }
                    echo "✅ Image pushed: ${DOCKER_IMAGE}:${DOCKER_TAG} and :latest"
                }
            }
        }

        // ──────────────────────────────────────────────────────────────────
        // Stage 4: Deploy to AWS Elastic Beanstalk
        // ──────────────────────────────────────────────────────────────────
        stage('Deploy to Elastic Beanstalk') {
            steps {
                withCredentials([[$class: 'AmazonWebServicesCredentialsBinding',
                                  credentialsId: AWS_CREDENTIALS,
                                  accessKeyVariable: 'AWS_ACCESS_KEY_ID',
                                  secretKeyVariable: 'AWS_SECRET_ACCESS_KEY']]) {
                    script {
                        def versionLabel = "v${BUILD_NUMBER}-${env.GIT_COMMIT?.take(7) ?: 'unknown'}"
                        def zipFile = "deploy-${versionLabel}.zip"

                        echo "🚀 Deploying version ${versionLabel} to Elastic Beanstalk..."

                        // Update Dockerrun.aws.json with the correct image tag
                        sh """
                            sed -i 's|yourdockerhubusername/crypto-ticker:latest|${DOCKER_IMAGE}:${DOCKER_TAG}|g' Dockerrun.aws.json
                        """

                        // Package the deployment artifact
                        sh """
                            zip -r ${zipFile} Dockerrun.aws.json .ebextensions/ 2>/dev/null || \
                            zip ${zipFile} Dockerrun.aws.json
                        """

                        // Upload to S3
                        sh """
                            aws s3 cp ${zipFile} s3://${S3_BUCKET}/${zipFile} --region ${AWS_REGION}
                        """

                        // Create new application version
                        sh """
                            aws elasticbeanstalk create-application-version \
                                --application-name ${EB_APP_NAME} \
                                --version-label ${versionLabel} \
                                --source-bundle S3Bucket=${S3_BUCKET},S3Key=${zipFile} \
                                --region ${AWS_REGION}
                        """

                        // Update environment to use new version
                        sh """
                            aws elasticbeanstalk update-environment \
                                --application-name ${EB_APP_NAME} \
                                --environment-name ${EB_ENV_NAME} \
                                --version-label ${versionLabel} \
                                --region ${AWS_REGION}
                        """

                        echo "✅ Deployment triggered — version: ${versionLabel}"
                        echo "🔗 Monitor at: https://console.aws.amazon.com/elasticbeanstalk/home?region=${AWS_REGION}"
                    }
                }
            }
        }
    }

    post {
        success {
            echo """
            ╔══════════════════════════════════════════════════════╗
            ║  ✅  PIPELINE SUCCEEDED                             ║
            ║  Image: ${DOCKER_IMAGE}:${DOCKER_TAG}               ║
            ║  EB App: ${EB_APP_NAME} → ${EB_ENV_NAME}            ║
            ╚══════════════════════════════════════════════════════╝
            """
        }
        failure {
            echo """
            ╔══════════════════════════════════════════════════════╗
            ║  ❌  PIPELINE FAILED                                ║
            ║  Check console output for details.                  ║
            ╚══════════════════════════════════════════════════════╝
            """
        }
        always {
            // Clean up workspace Docker images to save disk
            sh 'docker image prune -f || true'
            cleanWs()
        }
    }
}
