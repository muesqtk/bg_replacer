using System;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

class BackgroundReplacer
{
    static void Main(string[] args)
    {
        Console.WriteLine("(1) Replace standard backgrounds with custom image");
        Console.WriteLine("(2) Revert background change");
        Console.Write(" > ");
        string choice = Console.ReadLine();

        if (choice == "1")
        {
            Console.WriteLine("Enter image name, eg. background.jpg");
            Console.Write(" > ");
            string imageName = Console.ReadLine();

            if (File.Exists(imageName))
            {
                Replace(imageName);
            }
            else
            {
                Console.WriteLine("Not an image or file not found!");
            }
        }
        else if (choice == "2")
        {
            Revert();
        }

        Console.WriteLine("\nPress any key to exit...");
        Console.ReadKey();
    }

    static string GetBackgroundName(string filePath)
    {
        try
        {
            var lines = File.ReadAllLines(filePath); // Используем ReadAllLines для совместимости
            int lineNum = 1;

            foreach (var line in lines)
            {
                if (line.Contains(".jpg") || line.Contains(".png") || line.Contains(".jpeg"))
                {
                    // string.Format вместо $
                    Console.WriteLine(string.Format("\t\tFound background entry at line {0}", lineNum));

                    var match = Regex.Match(line, "\"(.+?)\"");
                    if (match.Success)
                    {
                        return match.Groups[1].Value;
                    }
                }
                lineNum++;
            }
        }
        catch (Exception ex)
        {
            Console.WriteLine(string.Format("\t\tError reading file: {0}", ex.Message));
        }
        return null;
    }

    static void Replace(string filename)
    {
        string[] directories = Directory.GetDirectories(Directory.GetCurrentDirectory());

        foreach (string dir in directories)
        {
            string folderName = Path.GetFileName(dir);
            Console.WriteLine(string.Format("Found folder \"{0}\"", folderName));

            string[] osuFiles = Directory.GetFiles(dir, "*.osu");

            foreach (string osuFile in osuFiles)
            {
                Console.WriteLine(string.Format("\tFound .osu file \"{0}\"", Path.GetFileName(osuFile)));
                string backgroundImage = GetBackgroundName(osuFile);

                if (string.IsNullOrEmpty(backgroundImage))
                {
                    Console.WriteLine("\t\tUnable to find a background entry, skipping");
                    continue;
                }

                string fullImagePath = Path.Combine(dir, backgroundImage);

                try
                {
                    if (File.Exists(fullImagePath))
                    {
                        string backupPath = fullImagePath + ".bak";

                        if (!File.Exists(backupPath))
                        {
                            File.Move(fullImagePath, backupPath);
                            Console.WriteLine(string.Format("\t\tSuccessfully backed up {0}", backgroundImage));
                        }
                        else
                        {
                            Console.WriteLine(string.Format("\t\tFile \"{0}\" is already backed up!", backgroundImage));
                        }

                        File.Copy(Path.Combine(Directory.GetCurrentDirectory(), filename), fullImagePath, true);
                        Console.WriteLine("\t\tSuccessfully copied new background!");
                    }
                }
                catch (Exception e)
                {
                    Console.WriteLine(string.Format("\t\tError: {0}", e.Message));
                }
            }
            Console.WriteLine();
        }
        Console.WriteLine("\nCompleted!");
    }

    static void Revert()
    {
        string[] directories = Directory.GetDirectories(Directory.GetCurrentDirectory());

        foreach (string dir in directories)
        {
            Console.WriteLine(string.Format("Found folder ({0})", Path.GetFileName(dir)));
            string[] bakFiles = Directory.GetFiles(dir, "*.bak");

            foreach (string bakFile in bakFiles)
            {
                Console.WriteLine(string.Format("\tFound .bak file \"{0}\"", Path.GetFileName(bakFile)));
                string originalFile = bakFile.Replace(".bak", "");

                try
                {
                    if (File.Exists(originalFile))
                    {
                        File.Delete(originalFile);
                    }
                    File.Move(bakFile, originalFile);
                    Console.WriteLine(string.Format("\t\tSuccessfully reverted background image {0}", Path.GetFileName(bakFile)));
                }
                catch (Exception e)
                {
                    Console.WriteLine(string.Format("\t\tFailed to revert! {0}", e.Message));
                }
            }
            Console.WriteLine();
        }
        Console.WriteLine("\nCompleted!");
    }
}
