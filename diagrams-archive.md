# diagrams-archive.md

These are the removed Mermaid diagrams from the original Wiki pages. Keep for schema redesign phase.

```mermaid
flowchart TD
    A[User pledges funds] --> B[WSP locks funds]
    B --> C[WSP updates CI Key]
```

---

```mermaid
sequenceDiagram
    participant WSP
    participant Redis
    participant Exchange
    WSP->>Redis: Credit Request
    Exchange->>Redis: Accept/Reject
    WSP->>Redis: Update CI
```

---

```mermaid
flowchart TD
    Pledge[WSP Pledge] --> CI[Update CI Key]
    CI --> Credit[Exchange grants credit]
```

---

```mermaid
flowchart TD
    Stream[Redis Stream] --> Consumer[Exchange Adapter]
    Consumer --> Processor[Business Logic]
    Processor --> Ack[Respond via Redis or DB]
```
