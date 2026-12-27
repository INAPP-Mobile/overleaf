// Initiate the single-node "overleaf" replica set on first boot.
// Runs from /docker-entrypoint-initdb.d (empty volume only), the
// same mechanism upstream's docker-compose uses, except the
// member host is this service's Railway private domain instead
// of the compose service name "mongo" — the Overleaf web service
// must be able to resolve the member host the replica set
// advertises, and only the private domain resolves on Railway.
const host = process.env.RAILWAY_PRIVATE_DOMAIN || 'mongo'
try {
  const status = rs.status()
  print(`replica set already initiated: ${status.set}`)
} catch (e) {
  print(`initiating replica set overleaf with member ${host}:27017`)
  rs.initiate({ _id: 'overleaf', members: [{ _id: 0, host: `${host}:27017` }] })
}
