import "reflect-metadata";
import express from "express";
import bodyParser from "body-parser";
import { createConnection, Connection } from "typeorm";
import { Post } from "./entity/Post";

const PORT = parseInt(process.env.PORT || "3000", 10);
const HOST = process.env.HOST || "0.0.0.0";
const NODE_ENV = process.env.NODE_ENV || "development";

let dbConnection: Connection | null = null;
let isShuttingDown = false;

const app = express();

app.use(bodyParser.json());
app.use(bodyParser.urlencoded({ extended: true }));

// Logging middleware
app.use((req, res, next) => {
    const start = Date.now();
    res.on("finish", () => {
        console.log(JSON.stringify({
            timestamp: new Date().toISOString(),
            method: req.method,
            path: req.path,
            status: res.statusCode,
            duration: `${Date.now() - start}ms`
        }));
    });
    next();
});

// Health endpoints
app.get("/health/live", (req, res) => {
    if (isShuttingDown) {
        return res.status(503).json({ status: "shutting down" });
    }
    res.json({ status: "healthy", uptime: process.uptime() });
});

app.get("/health/ready", async (req, res) => {
    if (isShuttingDown || !dbConnection?.isConnected) {
        return res.status(503).json({ status: "not ready" });
    }
    try {
        await dbConnection.query("SELECT 1");
        res.json({ status: "ready", database: "connected" });
    } catch (error) {
        res.status(503).json({ status: "not ready", error: "database failed" });
    }
});

// Metrics endpoint
app.get("/metrics", (req, res) => {
    const metrics = [
        `# HELP process_uptime_seconds Process uptime`,
        `# TYPE process_uptime_seconds gauge`,
        `process_uptime_seconds ${process.uptime()}`,
        `# HELP database_connected Database status`,
        `# TYPE database_connected gauge`,
        `database_connected ${dbConnection?.isConnected ? 1 : 0}`
    ];
    res.set("Content-Type", "text/plain");
    res.send(metrics.join("\n") + "\n");
});

// API routes
app.get("/posts", async (req, res) => {
    try {
        const posts = await dbConnection!.manager.find(Post);
        res.json(posts);
    } catch (error) {
        console.error(error);
        res.status(500).json({ error: "Internal server error" });
    }
});

app.get("/posts/:id", async (req, res) => {
    try {
        const post = await dbConnection!.manager.findOne(Post, req.params.id);
        if (!post) return res.status(404).json({ error: "Not found" });
        res.json(post);
    } catch (error) {
        res.status(500).json({ error: "Internal server error" });
    }
});

app.post("/posts", async (req, res) => {
    try {
        const { title, text } = req.body;
        if (!title || !text) {
            return res.status(400).json({ error: "Title and text required" });
        }
        const post = new Post();
        post.title = title;
        post.text = text;
        const saved = await dbConnection!.manager.save(post);
        res.status(201).json(saved);
    } catch (error) {
        res.status(500).json({ error: "Internal server error" });
    }
});

app.put("/posts/:id", async (req, res) => {
    try {
        const post = await dbConnection!.manager.findOne(Post, req.params.id);
        if (!post) return res.status(404).json({ error: "Not found" });
        const { title, text } = req.body;
        if (title) post.title = title;
        if (text) post.text = text;
        const updated = await dbConnection!.manager.save(post);
        res.json(updated);
    } catch (error) {
        res.status(500).json({ error: "Internal server error" });
    }
});

app.delete("/posts/:id", async (req, res) => {
    try {
        const result = await dbConnection!.manager.delete(Post, req.params.id);
        if (result.affected === 0) {
            return res.status(404).json({ error: "Not found" });
        }
        res.status(204).send();
    } catch (error) {
        res.status(500).json({ error: "Internal server error" });
    }
});

async function connectDatabase(retries = 5): Promise<Connection> {
    for (let i = 0; i < retries; i++) {
        try {
            console.log(`Connecting to database (${i + 1}/${retries})...`);
            return await createConnection();
        } catch (error) {
            console.error("Database connection failed:", error);
            if (i < retries - 1) await new Promise(r => setTimeout(r, 5000));
        }
    }
    throw new Error("Failed to connect to database");
}

async function gracefulShutdown(signal: string) {
    console.log(`${signal} received, shutting down...`);
    isShuttingDown = true;
    server.close(async () => {
        if (dbConnection?.isConnected) await dbConnection.close();
        process.exit(0);
    });
    setTimeout(() => process.exit(1), 30000);
}

let server: any;

async function startServer() {
    try {
        dbConnection = await connectDatabase();
        server = app.listen(PORT, HOST, () => {
            console.log(JSON.stringify({
                message: "Server started",
                port: PORT,
                environment: NODE_ENV
            }));
        });
        process.on("SIGTERM", () => gracefulShutdown("SIGTERM"));
        process.on("SIGINT", () => gracefulShutdown("SIGINT"));
    } catch (error) {
        console.error("Failed to start:", error);
        process.exit(1);
    }
}

startServer();
