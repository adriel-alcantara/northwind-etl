// Pipeline completo: ingestão na Bronze (Hop), testes das sources, transformação e documentação (dbt), nesta ordem.
// O Jenkins cria o job com este arquivo, copiado para a imagem; o código executado vem do último commit da main.
pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
        timeout(time: 30, unit: 'MINUTES')
        timestamps()
        // Com cargas de hora em hora, guarda o histórico das últimas 200 execuções (cerca de duas semanas e meia)
        // e os artefatos só das últimas 30, porque cada execução arquiva a documentação (cerca de 3 MB)
        buildDiscarder(logRotator(numToKeepStr: '200', artifactNumToKeepStr: '30'))
    }

    environment {
        // Saída do dbt em tempo real e sem códigos de cor, que o console do Jenkins não interpreta
        PYTHONUNBUFFERED = '1'
        DBT_USE_COLORS = 'false'
    }

    stages {
        stage('Checkout') {
            steps {
                // Começa de uma pasta vazia, só com o que está commitado na main.
                // O clone usa o git de linha de comando porque o plugin git do Jenkins não lê repositórios SHA-256.
                deleteDir()
                sh 'git clone --quiet --branch main file:///repo.git .'
                script {
                    // Mostra no histórico do job o commit que cada execução rodou
                    currentBuild.description = sh(returnStdout: true, script: 'git log -1 --format="%h: %s"').trim()
                }
            }
        }

        stage('Ambiente') {
            steps {
                dir('dbt') {
                    sh 'dbt deps'   // instala os pacotes do dbt (dbt_utils)
                    sh 'dbt debug'  // testa a conexão com o DW
                }
            }
        }

        stage('Ingestão') {
            steps {
                // O -pl informa ao Hop a pasta do projeto, que fica registrado só em memória.
                // A Bronze é recriada a cada carga, então repetir a ingestão após uma falha é seguro.
                retry(2) {
                    sh '"$HOP_HOME/hop-run.sh" -pl "NORTHWIND=$WORKSPACE/hop" -j NORTHWIND -r local -f "$WORKSPACE/hop/1.bronze/northwind/workflows/wkf_bronze.hwf"'
                }
            }
        }

        stage('Testes') {
            steps {
                dir('dbt') {
                    sh 'dbt source freshness'
                    // cautious: só os testes que dependem apenas das sources; a conciliação roda no dbt build
                    sh 'dbt test --select "source:*" --indirect-selection cautious'
                }
            }
        }

        stage('Transformação') {
            steps {
                dir('dbt') {
                    // Silver, Gold e auditorias, com os testes de cada modelo
                    sh 'dbt build --exclude "source:*" --indirect-selection cautious'
                }
            }
        }

        stage('Documentação') {
            steps {
                dir('dbt') {
                    sh 'dbt docs generate --static'
                    // A documentação gerada fica nos artefatos da execução
                    archiveArtifacts artifacts: 'target/static_index.html'
                }
            }
        }
    }
}
