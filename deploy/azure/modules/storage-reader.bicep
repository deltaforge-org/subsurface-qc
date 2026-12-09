// The app's identity may read a storage account's blobs (Storage Blob Data
// Reader), in the account's own resource group: a root of extraRoots.

@description('The storage account\'s name.')
param accountName string

@description('The principal id of the identity that reads.')
param principalId string

var blobDataReaderRole = '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'

resource account 'Microsoft.Storage/storageAccounts@2026-04-01' existing = {
  name: accountName
}

resource reads 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(account.id, principalId, blobDataReaderRole)
  scope: account
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', blobDataReaderRole)
    principalId: principalId
    principalType: 'ServicePrincipal'
  }
}
