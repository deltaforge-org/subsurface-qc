// DeltaForge Subsurface QC on Azure: the QC service on Container Apps.
//
// The Azure Marketplace offer's template (compiled to mainTemplate.json beside
// createUiDefinition.json by deploy/azure/package-marketplace.sh at the
// repository's root, plan subsurface-qc) and the template a business deploys
// itself; terraform/ is the same deployment for Terraform. Into a resource
// group:
//   - a Log Analytics workspace and a Container Apps environment that sends it
//     the service's lines;
//   - a user-assigned managed identity, the one identity the service runs as:
//     it reads the deliveries, writes the results, and pulls the
//     image from a private registry when one is named without a password;
//   - an ADLS Gen2 storage account that takes no shared key, with a container
//     `deliveries` (a root checks may read) and a container `qc-results` (where
//     the QC file of each file and asynchronous checks are kept), and a
//     lifecycle rule that deletes the checks after `resultsRetentionDays`;
//   - the container app: the service's settings from these parameters as its
//     environment variables, the callers' tokens from a secret, its probes, and
//     an HTTP and a CPU scale rule.
//
// The settings are the template's: each key of the service's configuration is
// the variable SSQC_ and the key in capitals (docs/service.md), and the app
// runs `serve` with no file, so an image's own /etc/subsurface-qc/service.yaml
// is not read. With no `rules` the service runs the built-in library alone, as
// the published image is; an image built FROM it with your rules
// (examples/service/Dockerfile) names them in `rules`. See README.md.

@description('Location for all resources.')
param location string = resourceGroup().location

@description('Short prefix for resource names: the container app is named so. Lowercase letters and digits.')
@minLength(3)
@maxLength(16)
param namePrefix string = 'subsurfaceqc'

@description('The Subsurface QC container image. Defaults to the published public image; an image built FROM it carries your rules.')
param image string = 'ghcr.io/deltaforge-org/subsurface-qc:latest'

@description('Private registry login server (e.g. <acr>.azurecr.io). Leave empty to pull the public image.')
param registryServer string = ''

@description('Private registry username. Only with registryPassword; leave both empty to pull with the app\'s managed identity.')
param registryUsername string = ''

@description('Private registry password or token. Leave empty to pull with the app\'s managed identity (AcrPull).')
@secure()
param registryPassword string = ''

@description('Resource id of the Azure Container Registry of registryServer, when it is pulled by identity: the template grants the app\'s identity AcrPull on it. Empty when the grant is made otherwise.')
param registryResourceId string = ''

@description('Rule files or folders inside the image, as the configuration\'s rules key names them. Empty runs the built-in library alone.')
param rules array = []

@description('Who may call the service: tokens (the holders of a token) or none (anyone; only behind a gateway that authenticates its callers).')
@allowed([
  'tokens'
  'none'
])
param auth string = 'tokens'

@description('The tokens callers present, each at least 16 characters, with commas between them. With auth tokens and none given, the service refuses to start.')
@secure()
param tokens string = ''

@description('The callers\' tokens kept in Azure Key Vault, in place of the tokens parameter: the URL of the secret holding them with commas between them (https://<vault>.vault.azure.net/secrets/<name>), which Container Apps reads with the app\'s identity. The identity needs Key Vault Secrets User on the vault (keyVaultResourceId grants it).')
param tokensKeyVaultSecretUrl string = ''

@description('The resource id of an Azure Key Vault whose secrets the app\'s identity may read (Key Vault Secrets User): the vault tokensKeyVaultSecretUrl names, and the one \${keyvault:...} references of serviceSettings (the rules repository\'s token or GitHub App key) name. Empty grants nothing.')
param keyVaultResourceId string = ''

@description('Whether the service takes requests from outside the Container Apps environment.')
param externalIngress bool = false

@description('Address ranges (CIDR) the ingress takes requests from. Empty takes every address.')
param allowedIpRanges array = []

@description('More locations checks may read beside the deliveries container: abfss:// URLs of the accounts readStorageAccountIds grants.')
param extraRoots array = []

@description('Resource ids of storage accounts the app\'s identity may read (Storage Blob Data Reader), for extraRoots.')
param readStorageAccountIds array = []

@description('Who may write deliveries into the deliveries container (Storage Blob Data Contributor): objects of principalId and principalType (User, Group or ServicePrincipal).')
param deliveryWriters array = []

@description('Days an asynchronous check\'s document is kept after it was last written.')
@minValue(1)
@maxValue(36500)
param resultsRetentionDays int = 30

@description('The storage account\'s redundancy.')
@allowed([
  'Standard_LRS'
  'Standard_ZRS'
  'Standard_GRS'
  'Standard_RAGRS'
  'Standard_GZRS'
  'Standard_RAGZRS'
])
param storageSku string = 'Standard_LRS'

@description('More keys of the service\'s configuration (docs/service.md): repositories (the rules repositories on GitHub, a list, each one\'s token or GitHub App key a \${keyvault:vault/name} reference read with the app\'s identity), max_runs, queue_seconds, run_seconds, max_files, jobs, max_queued, rules_refresh_seconds, rules_update, built_in, block_on, metadata, settle_seconds. listen, rules, roots, auth, results and drain_seconds are the template\'s; max_runs is httpConcurrency unless given here.')
param serviceSettings object = {}

@description('Seconds a replica told to stop gives the checks it holds; the platform\'s grace period is 20 seconds more.')
@minValue(0)
@maxValue(580)
param drainSeconds int = 20

@description('vCPU for each replica (Consumption: 0.25-4).')
param cpuCores string = '2.0'

@description('Memory for each replica (e.g. 4Gi). Must pair with cpuCores.')
param memory string = '4Gi'

@description('The fewest replicas; at least 1, as a CPU scale rule never scales to zero.')
@minValue(1)
@maxValue(300)
param minReplicas int = 1

@description('The most replicas.')
@minValue(1)
@maxValue(300)
param maxReplicas int = 5

@description('Checks a replica runs at once (the configuration\'s max_runs), and the requests open at once per replica before another is added.')
@minValue(1)
@maxValue(1024)
param httpConcurrency int = 2

@description('Average processor use (percent) above which a replica is added.')
@minValue(1)
@maxValue(100)
param cpuUtilization int = 70

@description('Days Log Analytics keeps the service\'s lines.')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Tags on every resource.')
param tags object = {}

// Built-in role definitions.
var blobDataReaderRole = '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'
var blobDataContributorRole = 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'

var storageName = '${take(namePrefix, 11)}${uniqueString(resourceGroup().id, namePrefix)}'
var dfsHost = '${storageName}.dfs.${environment().suffixes.storage}'
var deliveriesRoot = 'abfss://deliveries@${dfsHost}/'
var resultsLocation = 'abfss://qc-results@${dfsHost}/'
var registryByIdentity = !empty(registryServer) && empty(registryPassword)
var grantsRegistry = registryByIdentity && !empty(registryResourceId)
var registryParts = split(registryResourceId, '/')

// serviceSettings over the template's defaults, and the keys the template
// owns over both.
var configuration = union({
  max_runs: httpConcurrency
}, serviceSettings, {
  listen: '0.0.0.0:8080'
  rules: rules
  roots: concat([
    deliveriesRoot
  ], extraRoots)
  auth: auth == 'none' ? 'none' : {
    tokens_env: 'QC_TOKENS'
  }
  results: resultsLocation
  drain_seconds: drainSeconds
})

var tokenList = join(map(filter(split(tokens, ','), token => !empty(trim(token))), token => trim(token)), ',')

// Each key of the configuration as the service's environment variable, SSQC_
// and the key in capitals, holding the value as JSON, which the service reads
// as YAML: string([value]) is the value's JSON inside [ ], whatever its type.
// A space goes first: Azure Resource Manager reads a text that begins with [
// and ends with ] as one of its expressions, so a list (roots, rules,
// repositories) refused the deployment ("The language expression ... is not
// valid"); YAML and JSON read the value with the space before it alike.
var settingVariables = [for setting in items(configuration): {
  name: 'SSQC_${toUpper(setting.key)}'
  // concat, as an interpolation may not hold the array literal [setting.value].
  #disable-next-line prefer-interpolation
  value: concat(' ', substring(string([setting.value]), 1, max(0, length(string([setting.value])) - 2)))
}]

var appRegistries = empty(registryServer) ? [] : (registryByIdentity
  ? [
      {
        server: registryServer
        identity: identity.id
      }
    ]
  : [
      {
        server: registryServer
        username: registryUsername
        passwordSecretRef: 'registry-password'
      }
    ])

// The callers' tokens, with commas between them, given to the service as
// QC_TOKENS (auth.tokens_env): from Key Vault when tokensKeyVaultSecretUrl
// names them there, read by Container Apps with the app's identity, so they
// never pass through the deployment; else the tokens parameter.
var tokensFromKeyVault = auth == 'tokens' && !empty(tokensKeyVaultSecretUrl)
var tokenSecrets = tokensFromKeyVault ? [
  {
    name: 'qc-tokens'
    keyVaultUrl: tokensKeyVaultSecretUrl
    identity: identity.id
  }
] : (auth == 'tokens' && !empty(tokenList) ? [
  {
    name: 'qc-tokens'
    value: tokenList
  }
] : [])

var grantsKeyVault = !empty(keyVaultResourceId)
var keyVaultParts = split(keyVaultResourceId, '/')

var tokenVariables = [for secret in tokenSecrets: {
  name: 'QC_TOKENS'
  secretRef: secret.name
}]

var appSecrets = concat(tokenSecrets, empty(registryServer) || registryByIdentity ? [] : [
  {
    name: 'registry-password'
    value: registryPassword
  }
])

// Customer usage attribution (Azure Marketplace tracking) for the Subsurface QC
// offer. Partner Center injects this pid resource into a package by itself
// only when the template holds no Microsoft.Resources/deployments of its own,
// and this one does (the registryPull and storageReaders modules compile to
// nested deployments), so it would reject the package as "utilizes resources
// of type Microsoft.Resources/deployments for purposes other than customer
// usage attribution". The tracking resource is therefore declared here, as the
// platform's templates do (deploy/azure/licensed.bicep): an empty nested
// deployment whose name is the offer's Customer usage attribution ID exactly as
// the plan's Technical configuration page in Partner Center shows it. It
// deploys nothing.
#disable-next-line no-deployments-resources
resource partnerCenterAttribution 'Microsoft.Resources/deployments@2025-04-01' = {
  name: 'pid-72b69539-9480-4229-b621-812e76e4e23e-partnercenter'
  properties: {
    mode: 'Incremental'
    template: {
      '$schema': 'https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#'
      contentVersion: '1.0.0.0'
      resources: []
    }
  }
}

resource logs 'Microsoft.OperationalInsights/workspaces@2025-07-01' = {
  name: '${namePrefix}-logs'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource appEnvironment 'Microsoft.App/managedEnvironments@2026-01-01' = {
  name: '${namePrefix}-env'
  location: location
  tags: tags
  properties: {
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsConfiguration: {
        customerId: logs.properties.customerId
        sharedKey: logs.listKeys().primarySharedKey
      }
    }
  }
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: '${namePrefix}-identity'
  location: location
  tags: tags
}

resource storage 'Microsoft.Storage/storageAccounts@2026-04-01' = {
  name: storageName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: storageSku
  }
  properties: {
    isHnsEnabled: true
    allowSharedKeyAccess: false
    defaultToOAuthAuthentication: true
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    publicNetworkAccess: 'Enabled'
  }
}

resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2026-04-01' = {
  parent: storage
  name: 'default'
}

resource deliveries 'Microsoft.Storage/storageAccounts/blobServices/containers@2026-04-01' = {
  parent: blobs
  name: 'deliveries'
  properties: {
    publicAccess: 'None'
  }
}

resource results 'Microsoft.Storage/storageAccounts/blobServices/containers@2026-04-01' = {
  parent: blobs
  name: 'qc-results'
  properties: {
    publicAccess: 'None'
  }
}

resource retention 'Microsoft.Storage/storageAccounts/managementPolicies@2026-04-01' = {
  parent: storage
  name: 'default'
  properties: {
    policy: {
      rules: [
        {
          name: 'delete-old-checks'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              blobTypes: [
                'blockBlob'
              ]
              prefixMatch: [
                'qc-results/checks/'
              ]
            }
            actions: {
              baseBlob: {
                delete: {
                  daysAfterModificationGreaterThan: resultsRetentionDays
                }
              }
            }
          }
        }
      ]
    }
  }
  dependsOn: [
    results
  ]
}

resource readsDeliveries 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(deliveries.id, identity.id, blobDataReaderRole)
  scope: deliveries
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobDataReaderRole)
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource writesResults 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(results.id, identity.id, blobDataContributorRole)
  scope: results
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobDataContributorRole)
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource writesDeliveries 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for writer in deliveryWriters: {
  name: guid(deliveries.id, writer.principalId, blobDataContributorRole)
  scope: deliveries
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobDataContributorRole)
    principalId: writer.principalId
    principalType: writer.principalType
  }
}]

module registryPull 'modules/registry-pull.bicep' = if (grantsRegistry) {
  name: '${namePrefix}-registry-pull'
  scope: resourceGroup(grantsRegistry ? registryParts[2] : subscription().subscriptionId, grantsRegistry ? registryParts[4] : resourceGroup().name)
  params: {
    registryName: grantsRegistry ? last(registryParts) : ''
    principalId: identity.properties.principalId
  }
}

module keyVaultReader 'modules/key-vault-reader.bicep' = if (grantsKeyVault) {
  name: '${namePrefix}-key-vault-reader'
  scope: resourceGroup(grantsKeyVault ? keyVaultParts[2] : subscription().subscriptionId, grantsKeyVault ? keyVaultParts[4] : resourceGroup().name)
  params: {
    vaultName: grantsKeyVault ? last(keyVaultParts) : ''
    principalId: identity.properties.principalId
  }
}

module storageReaders 'modules/storage-reader.bicep' = [for (accountId, index) in readStorageAccountIds: {
  name: '${namePrefix}-storage-reader-${index}'
  scope: resourceGroup(split(accountId, '/')[2], split(accountId, '/')[4])
  params: {
    accountName: last(split(accountId, '/'))
    principalId: identity.properties.principalId
  }
}]

resource app 'Microsoft.App/containerApps@2026-01-01' = {
  name: namePrefix
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identity.id}': {}
    }
  }
  properties: {
    environmentId: appEnvironment.id
    configuration: {
      activeRevisionsMode: 'Single'
      ingress: {
        external: externalIngress
        targetPort: 8080
        transport: 'http'
        allowInsecure: false
        traffic: [
          {
            latestRevision: true
            weight: 100
          }
        ]
        ipSecurityRestrictions: [for (range, index) in allowedIpRanges: {
          name: 'allow-${index}'
          action: 'Allow'
          ipAddressRange: range
        }]
      }
      registries: appRegistries
      secrets: appSecrets
    }
    template: {
      terminationGracePeriodSeconds: drainSeconds + 20
      containers: [
        {
          name: 'subsurface-qc'
          image: image
          args: [
            'serve'
          ]
          env: concat([
            {
              // The identity the service reads and writes storage as.
              name: 'AZURE_CLIENT_ID'
              value: identity.properties.clientId
            }
          ], tokenVariables, settingVariables)
          resources: {
            cpu: json(cpuCores)
            memory: memory
          }
          probes: [
            {
              type: 'Startup'
              httpGet: {
                path: '/healthz'
                port: 8080
              }
              initialDelaySeconds: 5
              periodSeconds: 15
              timeoutSeconds: 5
              failureThreshold: 10
            }
            {
              type: 'Liveness'
              httpGet: {
                path: '/healthz'
                port: 8080
              }
              periodSeconds: 30
              timeoutSeconds: 5
              failureThreshold: 3
            }
            {
              type: 'Readiness'
              httpGet: {
                path: '/readyz'
                port: 8080
              }
              periodSeconds: 10
              timeoutSeconds: 5
              failureThreshold: 3
            }
          ]
        }
      ]
      scale: {
        minReplicas: minReplicas
        maxReplicas: maxReplicas
        rules: [
          {
            name: 'requests'
            http: {
              metadata: {
                concurrentRequests: string(httpConcurrency)
              }
            }
          }
          {
            name: 'cpu'
            custom: {
              type: 'cpu'
              metadata: {
                type: 'Utilization'
                value: string(cpuUtilization)
              }
            }
          }
        ]
      }
    }
  }
  dependsOn: [
    readsDeliveries
    writesResults
    registryPull
    // A revision reads its Key Vault secrets as it starts.
    keyVaultReader
  ]
}

var serviceFqdn = app.properties.configuration.ingress.fqdn

output step1_PutDeliveries string = 'Put deliveries in the container deliveries of storage account ${storage.name}, as a delivery writer (Storage Blob Data Contributor on the container; deliveryWriters grants it): az storage blob upload-batch --auth-mode login --account-name ${storage.name} --destination deliveries --destination-path <folder> --source <local folder>.'
output step2_CheckADelivery string = 'POST https://${serviceFqdn}/v1/folder with Authorization: Bearer <token> and {"location": "${deliveriesRoot}<folder>/"}: the delivery\'s verdict, the files that are ready, and those kept back with why. An answer that takes long is 202 with the address to ask again. The API is in docs/service.md of github.com/deltaforge-org/subsurface-qc.'
output step3_ReadTheServiceLines string = 'Each check and request is a line in Log Analytics workspace ${logs.name}: ContainerAppConsoleLogs_CL where ContainerAppName_s is ${app.name}.'

@description('The service\'s API, behind the ingress.')
output serviceEndpoint string = 'https://${serviceFqdn}'

@description('The service\'s host name.')
output serviceFqdn string = serviceFqdn

@description('The container app\'s name.')
output appName string = app.name

@description('The root deliveries are put under for a check.')
output deliveriesRoot string = deliveriesRoot

@description('Where the QC file of each file and the asynchronous checks are kept.')
output resultsLocation string = resultsLocation

@description('The storage account of the deliveries and the results.')
output storageAccountName string = storage.name

@description('The principal id of the identity the service runs as, for granting it more storage or a registry.')
output identityPrincipalId string = identity.properties.principalId

@description('The client id of the identity the service runs as.')
output identityClientId string = identity.properties.clientId

@description('The Log Analytics workspace the service\'s lines go to.')
output logAnalyticsWorkspaceId string = logs.id
