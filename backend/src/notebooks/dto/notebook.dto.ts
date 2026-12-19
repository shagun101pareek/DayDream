import { IsOptional, IsString, MaxLength, MinLength } from 'class-validator';

export class CreateNotebookDto {
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  title!: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  coverStyle?: string;
}

export class UpdateNotebookDto {
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  title?: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  coverStyle?: string;
}
