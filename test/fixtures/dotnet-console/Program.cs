// LiveNiro fixture: a .NET console program. A to-do list driven by typed commands.
var todos = new List<string> { "Read chapter 4", "Finish the lab report" };
Console.WriteLine("=== Todo CLI (.NET) ===");
Console.WriteLine("Commands: list, add <task>, done <n>, quit");
while (true)
{
    Console.Write("\n> ");
    var line = Console.ReadLine();
    if (line is null || line == "quit") break;
    if (line == "list") { for (int i = 0; i < todos.Count; i++) Console.WriteLine($"{i + 1}. {todos[i]}"); }
    else if (line.StartsWith("add ")) { todos.Add(line[4..]); Console.WriteLine($"Added. {todos.Count} tasks."); }
    else if (line.StartsWith("done ") && int.TryParse(line[5..], out var n) && n >= 1 && n <= todos.Count)
    { Console.WriteLine($"Completed: {todos[n - 1]}"); todos.RemoveAt(n - 1); }
    else Console.WriteLine("Unknown command.");
}
Console.WriteLine("Bye!");
