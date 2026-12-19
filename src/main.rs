mod todo;
use crate::todo::*;
use clap::{Args, Parser, Subcommand};

#[derive(Parser, Debug)]
#[command(version)]
struct Cli {
    #[command(subcommand)]
    command: Option<Commands>,

    #[command(flatten)]
    filter_flag: Option<FilterFlag>,
}

#[derive(Debug, Args)]
#[group(required = false, multiple = false)]
struct FilterFlag {
    /// list only tasks that are not checked
    #[arg(short, long)]
    unchecked_only: bool,

    /// list only tasks that are checked
    #[arg(short, long)]
    checked_only: bool,
}

#[derive(Debug, Subcommand)]
enum Commands {
    /// lists all tasks
    #[clap(alias = "ls")]
    List {},
    /// adds a task
    #[clap(alias = "a")]
    Add {
        /// title and other properties of the task to be added
        content: Vec<String>,
    },
    /// remove one or more tasks
    #[clap(alias = "rm")]
    Remove {
        /// IDs of the tasks to remove
        ids: Vec<usize>,
    },
    /// check off a task
    #[clap(alias = "d")]
    Done {
        /// IDs of the tasks to mark done
        ids: Vec<usize>,
    },
    /// uncheck a task that is already done
    #[clap(alias = "u")]
    Uncheck {
        /// IDs of the tasks to mark todo
        ids: Vec<usize>,
    },
}

impl From<Option<FilterFlag>> for FilterOption {
    fn from(ff: Option<FilterFlag>) -> Self {
        let Some(ff) = ff else {
            return FilterOption::None;
        };
        if ff.checked_only {
            FilterOption::CheckedOnly
        } else if ff.unchecked_only {
            FilterOption::UncheckedOnly
        } else {
            FilterOption::None
        }
    }
}

fn main() {
    let args = Cli::parse();

    // set up the configuration
    let conf_file: ConfigFile = ConfigFile::init();
    let conf_todo = TodoConfig::new(&conf_file).override_filter(args.filter_flag.into());
    let complete_path = conf_file.path.todo_path.join(&conf_file.path.todo_filename); // TODO: nasty workaround but best until fixed

    // get the todos
    let mut todos = Todo::new(); // get empty parser
    todos.todo_list = strings_to_todo(read_lines(&complete_path), &conf_todo); // populate parser

    match &args.command {
        Some(Commands::List {}) => todos.list_all(),
        Some(Commands::Add { content }) => todos.add(content, &conf_todo, &conf_file),
        Some(Commands::Remove { ids }) => todos.remove(ids, complete_path),
        Some(Commands::Done { ids }) => todos.done(ids, &conf_file, &conf_todo),
        Some(Commands::Uncheck { ids }) => todos.uncheck(ids, &conf_file, &conf_todo),
        None => todos.list_all(),
    }
}
