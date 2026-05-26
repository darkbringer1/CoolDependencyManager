import Foundation

// MARK: - Simple Dependency Graph

public struct DependencyGraph {
    private var vertices: Set<String> = []
    private var edges: [String: Set<String>] = [:] // vertex -> dependencies

    public init() {}

    // MARK: - Graph Building

    public mutating func addVertex(_ vertex: String) {
        vertices.insert(vertex)
        if edges[vertex] == nil {
            edges[vertex] = []
        }
    }

    public mutating func addEdge(from dependency: String, to dependent: String) {
        addVertex(dependency)
        addVertex(dependent)
        edges[dependent]?.insert(dependency)
    }

    // MARK: - Topological Sort (Kahn's Algorithm)

    public func topologicalSort() -> [String]? {
        var inDegree: [String: Int] = [:]
        var adjList: [String: Set<String>] = [:]

        for vertex in vertices {
            inDegree[vertex] = 0
            adjList[vertex] = []
        }

        for (dependent, dependencies) in edges {
            for dependency in dependencies {
                adjList[dependency]?.insert(dependent)
                inDegree[dependent, default: 0] += 1
            }
        }

        var queue: [String] = []
        for (vertex, degree) in inDegree {
            if degree == 0 {
                queue.append(vertex)
            }
        }

        var result: [String] = []

        while !queue.isEmpty {
            let current = queue.removeFirst()
            result.append(current)

            for neighbor in adjList[current] ?? [] {
                inDegree[neighbor]? -= 1
                if inDegree[neighbor] == 0 {
                    queue.append(neighbor)
                }
            }
        }

        if result.count != vertices.count {
            return nil
        }

        return result
    }

    // MARK: - Cycle Detection

    public func detectCycles() -> [[String]] {
        var visited: Set<String> = []
        var recursionStack: Set<String> = []
        var cycles: [[String]] = []
        var currentPath: [String] = []

        func dfs(_ vertex: String) -> Bool {
            visited.insert(vertex)
            recursionStack.insert(vertex)
            currentPath.append(vertex)

            for dependency in edges[vertex] ?? [] {
                if !visited.contains(dependency) {
                    if dfs(dependency) {
                        return true
                    }
                } else if recursionStack.contains(dependency) {
                    if let startIndex = currentPath.firstIndex(of: dependency) {
                        let cycle = Array(currentPath[startIndex...])
                        cycles.append(cycle)
                    }
                    return true
                }
            }

            recursionStack.remove(vertex)
            currentPath.removeLast()
            return false
        }

        for vertex in vertices where !visited.contains(vertex) {
            _ = dfs(vertex)
        }

        return cycles
    }

    // MARK: - Utilities

    public var vertexCount: Int { vertices.count }
    public var edgeCount: Int { edges.values.reduce(0) { $0 + $1.count } }

    public func dependencies(for vertex: String) -> Set<String> {
        edges[vertex] ?? []
    }
}
