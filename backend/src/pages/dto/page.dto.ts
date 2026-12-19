import { Type } from 'class-transformer';
import {
  IsInt,
  IsNumber,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export class CreatePageDto {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  @Max(10_000)
  pageIndex?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(100)
  @Max(5000)
  width?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(100)
  @Max(8000)
  height?: number;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  backgroundStyle?: string;
}

export class UpdatePageDto {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  @Max(10_000)
  pageIndex?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(100)
  @Max(5000)
  width?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(100)
  @Max(8000)
  height?: number;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  backgroundStyle?: string;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  contentRevision?: number;
}
