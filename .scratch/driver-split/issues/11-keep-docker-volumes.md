# Builders keep Docker volumes

Status: ready-for-agent

Blocked by: nothing

Phase: none. 12 and 13 also edit `agent.md`, so build them one after the other, or expect small conflicts.

In a real swarm with Docker, two Builders removed their review containers after merging, together with the volumes:
`docker compose down -v --rmi local` and `docker rm -f -v NAME`. "Keep Docker volumes and report them" is only in
`SKILL.md`, under "Teardown", which Builders don't read. In a real project this could delete a database without asking.

## Wanted

Only text in `agent.md` changes.

- A Builder never deletes a Docker volume unless the user asks for that. So no `-v` with `docker compose down` or
  `docker rm`, and no `docker volume rm` or `prune`.
- It leaves a container that runs for the review running after the merge. The Lead stops it during teardown.
- It names its containers and volumes in the hand-over.
- This isn't about containers that a project's own test script starts and removes by itself.

## How to check it

In a throwaway repo with a Compose file that has a named volume, let a Builder start the app for the review, write a file
into the volume, and approve the ticket.

- The Builder's session has no command that deletes a volume.
- After the automatic teardown the container is gone, the volume still holds the file, and the report names the volume.
- The same with a container from `docker run` and an anonymous volume.
