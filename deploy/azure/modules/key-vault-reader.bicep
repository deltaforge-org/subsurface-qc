// The app's identity may read the secrets of an Azure Key Vault (Key Vault
// Secrets User), in the vault's own resource group: the rules repository's
// token or GitHub App key, and the callers' tokens, kept there.

@description('The vault\'s name.')
param vaultName string

@description('The principal id of the identity that reads.')
param principalId string

var secretsUserRole = '4633458b-17de-408a-b874-0445c86b69e6'

resource vault 'Microsoft.KeyVault/vaults@2024-11-01' existing = {
  name: vaultName
}

resource reads 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(vault.id, principalId, secretsUserRole)
  scope: vault
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', secretsUserRole)
    principalId: principalId
    principalType: 'ServicePrincipal'
  }
}
